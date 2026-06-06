import Foundation
import SwiftData

/// Orchestrates one categorization: gather context, call the LLM, write results back.
/// MainActor-bound because it touches the SwiftData main context.
@MainActor
final class Categorizer {
    private let provider: LLMProvider
    private let context: ModelContext

    init(provider: LLMProvider, context: ModelContext) {
        self.provider = provider
        self.context = context
    }

    /// Process by id so the call survives across the async boundary without passing the model.
    func process(thoughtID: UUID) async {
        guard let thought = fetchThought(id: thoughtID) else { return }
        let raw = thought.rawText
        let categories = existingCategoryNames()

        do {
            let result = try await provider.categorize(
                rawText: raw,
                existingCategories: categories,
                now: .now
            )
            apply(result, to: thought)
        } catch {
            // Leave as .uncategorized; the Review panel surfaces it for retry.
            thought.aiReasoning = "Categorization failed: \(error.localizedDescription)"
            thought.updatedAt = .now
            try? context.save()
        }
    }

    /// Re-run categorization for a thought the user asks to retry.
    func retry(thoughtID: UUID) async { await process(thoughtID: thoughtID) }

    // MARK: - Writes

    private func apply(_ result: Categorization, to thought: Thought) {
        thought.category = findOrCreateCategory(named: result.category)
        thought.priority = result.priority
        thought.dueDate = result.dueDate
        thought.recurrence = result.recurrence
        thought.aiReasoning = result.reasoning
        thought.status = .open
        thought.updatedAt = .now
        try? context.save()
    }

    private func findOrCreateCategory(named rawName: String) -> Category {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let fallback = name.isEmpty ? "uncategorized" : name

        let descriptor = FetchDescriptor<Category>(
            predicate: #Predicate { $0.name == fallback }
        )
        if let existing = try? context.fetch(descriptor).first {
            return existing
        }
        let category = Category(name: fallback)
        context.insert(category)
        return category
    }

    // MARK: - Reads

    private func fetchThought(id: UUID) -> Thought? {
        let descriptor = FetchDescriptor<Thought>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(descriptor).first
    }

    private func existingCategoryNames() -> [String] {
        let descriptor = FetchDescriptor<Category>(sortBy: [SortDescriptor(\.name)])
        return (try? context.fetch(descriptor).map(\.name)) ?? []
    }
}
