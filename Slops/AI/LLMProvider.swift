import Foundation

/// Structured result of categorizing one thought. Backend-agnostic.
struct Categorization: Sendable {
    var category: String
    var isNewCategory: Bool
    var priority: Priority
    var dueDate: Date?
    var recurrence: Recurrence
    var reasoning: String
}

enum LLMError: Error, LocalizedError {
    case missingAPIKey
    case badResponse(String)
    case decoding(String)
    case http(Int, String)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey: return "No API key set. Add one in Settings."
        case .badResponse(let s): return "Unexpected response: \(s)"
        case .decoding(let s): return "Could not parse response: \(s)"
        case .http(let code, let s): return "HTTP \(code): \(s)"
        }
    }
}

/// Lightweight snapshot passed to digest — avoids crossing actor boundaries with SwiftData models.
struct ThoughtSnapshot: Sendable {
    let rawText: String
    let priority: Priority?
    let category: String?
    let dueDate: Date?
    let recurrence: Recurrence
    let isOverdue: Bool
    let isDueToday: Bool
}

/// Swap implementations to change AI backend. Gemini is the current impl.
protocol LLMProvider: Sendable {
    func categorize(rawText: String, existingCategories: [String], now: Date) async throws -> Categorization
    /// Analyze open thoughts and return a short actionable digest (2-4 sentences).
    func digest(thoughts: [ThoughtSnapshot], now: Date) async throws -> String
}
