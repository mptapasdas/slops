import Foundation
import SwiftData

// MARK: - Enums

enum ThoughtStatus: String, Codable, CaseIterable {
    case uncategorized   // saved, not yet processed (or AI call failed)
    case open            // active, categorized
    case done
    case archived
}

enum Priority: String, Codable, CaseIterable, Comparable {
    case low, medium, high

    private var rank: Int {
        switch self {
        case .low: return 0
        case .medium: return 1
        case .high: return 2
        }
    }

    static func < (lhs: Priority, rhs: Priority) -> Bool { lhs.rank < rhs.rank }

    var label: String { rawValue.capitalized }
}

enum Recurrence: String, Codable, CaseIterable {
    case none, daily, weekly, monthly

    var label: String { self == .none ? "One-off" : rawValue.capitalized }
}

// MARK: - Models

@Model
final class Category {
    @Attribute(.unique) var name: String
    var createdAt: Date

    @Relationship(deleteRule: .nullify, inverse: \Thought.category)
    var thoughts: [Thought] = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }
}

@Model
final class Thought {
    var id: UUID
    var rawText: String
    var createdAt: Date
    var updatedAt: Date

    var statusRaw: String
    var priorityRaw: String?
    var recurrenceRaw: String

    var category: Category?
    var dueDate: Date?
    var aiReasoning: String?
    var corrected: Bool

    init(
        rawText: String,
        createdAt: Date = .now,
        status: ThoughtStatus = .uncategorized
    ) {
        self.id = UUID()
        self.rawText = rawText
        self.createdAt = createdAt
        self.updatedAt = createdAt
        self.statusRaw = status.rawValue
        self.priorityRaw = nil
        self.recurrenceRaw = Recurrence.none.rawValue
        self.category = nil
        self.dueDate = nil
        self.aiReasoning = nil
        self.corrected = false
    }

    // Typed accessors over the stored raw strings (SwiftData stores primitives cleanly).
    var status: ThoughtStatus {
        get { ThoughtStatus(rawValue: statusRaw) ?? .uncategorized }
        set { statusRaw = newValue.rawValue }
    }

    var priority: Priority? {
        get { priorityRaw.flatMap(Priority.init(rawValue:)) }
        set { priorityRaw = newValue?.rawValue }
    }

    var recurrence: Recurrence {
        get { Recurrence(rawValue: recurrenceRaw) ?? .none }
        set { recurrenceRaw = newValue.rawValue }
    }
}
