import Foundation

/// Gemini implementation of `LLMProvider` using the Generative Language REST API
/// with structured JSON output (`responseSchema`).
struct GeminiProvider: LLMProvider {
    var model: String = "gemini-2.5-flash"
    var session: URLSession = .shared

    func categorize(rawText: String, existingCategories: [String], now: Date) async throws -> Categorization {
        guard let key = KeyStore.geminiAPIKey, !key.isEmpty else {
            throw LLMError.missingAPIKey
        }

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(
            withJSONObject: requestBody(rawText: rawText, existingCategories: existingCategories, now: now)
        )

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw LLMError.badResponse("no HTTP response")
        }
        guard (200..<300).contains(http.statusCode) else {
            throw LLMError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }

        let jsonText = try extractText(from: data)
        return try map(jsonText: jsonText, now: now)
    }

    // MARK: - Request

    private func requestBody(rawText: String, existingCategories: [String], now: Date) -> [String: Any] {
        let today = Self.dateFormatter.string(from: now)
        let catList = existingCategories.isEmpty
            ? "(none yet)"
            : existingCategories.joined(separator: ", ")

        let system = """
        You are a triage engine for a personal thought-dump app. The user dumps a raw \
        thought; you classify it.

        Rules:
        - Reuse an EXISTING category whenever the thought reasonably fits one. Only set \
          isNewCategory=true and invent a new short, lowercase category when the thought is \
          genuinely novel. Keep new category names broad and reusable (e.g. "purchases", \
          "bills", "side projects", "tasks", "ideas").
        - priority is one of: low, medium, high. Time-sensitive or money/obligation items \
          (bills, rent) lean high. Open-ended ideas lean low.
        - dueDate: infer a concrete date as YYYY-MM-DD only if the thought implies one \
          (e.g. "pay rent" -> end of this month, "buy milk" -> within a couple of days). \
          Otherwise null. Today is \(today).
        - recurrence is one of: none, daily, weekly, monthly. Rent/subscriptions are usually monthly.
        - reasoning: one short sentence explaining the classification.

        Existing categories: \(catList)
        """

        return [
            "systemInstruction": ["parts": [["text": system]]],
            "contents": [["role": "user", "parts": [["text": rawText]]]],
            "generationConfig": [
                "temperature": 0.2,
                "responseMimeType": "application/json",
                "responseSchema": Self.responseSchema,
            ],
        ]
    }

    private static var responseSchema: [String: Any] {[
        "type": "OBJECT",
        "properties": [
            "category": ["type": "STRING"],
            "isNewCategory": ["type": "BOOLEAN"],
            "priority": ["type": "STRING", "enum": ["low", "medium", "high"]],
            "dueDate": ["type": "STRING", "nullable": true],
            "recurrence": ["type": "STRING", "enum": ["none", "daily", "weekly", "monthly"]],
            "reasoning": ["type": "STRING"],
        ],
        "required": ["category", "isNewCategory", "priority", "recurrence", "reasoning"],
        "propertyOrdering": ["category", "isNewCategory", "priority", "dueDate", "recurrence", "reasoning"],
    ]}

    // MARK: - Response

    private struct DTO: Decodable {
        let category: String
        let isNewCategory: Bool
        let priority: String
        let dueDate: String?
        let recurrence: String
        let reasoning: String
    }

    /// Pull the model's JSON text out of the Gemini envelope.
    private func extractText(from data: Data) throws -> String {
        guard
            let root = try JSONSerialization.jsonObject(with: data) as? [String: Any],
            let candidates = root["candidates"] as? [[String: Any]],
            let first = candidates.first,
            let content = first["content"] as? [String: Any],
            let parts = content["parts"] as? [[String: Any]],
            let text = parts.first?["text"] as? String
        else {
            throw LLMError.badResponse(String(data: data, encoding: .utf8) ?? "unparseable")
        }
        return text
    }

    private func map(jsonText: String, now: Date) throws -> Categorization {
        guard let data = jsonText.data(using: .utf8) else {
            throw LLMError.decoding("non-utf8 model output")
        }
        let dto: DTO
        do {
            dto = try JSONDecoder().decode(DTO.self, from: data)
        } catch {
            throw LLMError.decoding("\(error.localizedDescription): \(jsonText)")
        }

        let due: Date? = dto.dueDate
            .flatMap { $0.isEmpty ? nil : $0 }
            .flatMap { Self.dateFormatter.date(from: String($0.prefix(10))) }

        return Categorization(
            category: dto.category.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
            isNewCategory: dto.isNewCategory,
            priority: Priority(rawValue: dto.priority.lowercased()) ?? .medium,
            dueDate: due,
            recurrence: Recurrence(rawValue: dto.recurrence.lowercased()) ?? .none,
            reasoning: dto.reasoning
        )
    }

    private static var dateFormatter: DateFormatter {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian)
        f.locale = Locale(identifier: "en_US_POSIX")
        f.dateFormat = "yyyy-MM-dd"
        return f
    }

    // MARK: - Digest

    func digest(thoughts: [ThoughtSnapshot], now: Date) async throws -> String {
        guard let key = KeyStore.geminiAPIKey, !key.isEmpty else {
            throw LLMError.missingAPIKey
        }
        guard !thoughts.isEmpty else { return "No open thoughts to summarize." }

        let lines = thoughts.prefix(20).map { t -> String in
            var parts = [t.rawText]
            if let p = t.priority { parts.append("[\(p.rawValue) priority]") }
            if let c = t.category { parts.append("[category: \(c)]") }
            if t.isOverdue  { parts.append("[OVERDUE]") }
            if t.isDueToday { parts.append("[DUE TODAY]") }
            if let d = t.dueDate, !t.isOverdue, !t.isDueToday {
                parts.append("[due: \(Self.dateFormatter.string(from: d))]")
            }
            if t.recurrence != .none { parts.append("[\(t.recurrence.rawValue)]") }
            return "• " + parts.joined(separator: " ")
        }.joined(separator: "\n")

        let today = Self.dateFormatter.string(from: now)
        // User-editable instructions + the app-supplied date context.
        let systemPrompt = "\(KeyStore.digestPrompt)\n\nToday is \(today)."

        let body: [String: Any] = [
            "systemInstruction": ["parts": [["text": systemPrompt]]],
            "contents": [["role": "user", "parts": [["text": lines]]]],
            "generationConfig": ["temperature": 0.5, "maxOutputTokens": 2000],
        ]

        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(model):generateContent")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(key, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONSerialization.data(withJSONObject: body)

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw LLMError.badResponse("no HTTP response") }
        guard (200..<300).contains(http.statusCode) else {
            throw LLMError.http(http.statusCode, String(data: data, encoding: .utf8) ?? "")
        }
        return try extractText(from: data)
    }
}
