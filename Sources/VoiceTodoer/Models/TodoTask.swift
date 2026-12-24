import Foundation

enum TaskStatus: String, Codable, CaseIterable, Sendable {
    case todo
    case doing
    case done
}

/// Represents a task stored locally on the device.
struct TodoTask: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    var title: String
    var notes: String?
    var dueDate: Date?
    var category: String?
    var status: TaskStatus
    var isArchived: Bool
    var completedAt: Date?
    let createdAt: Date

    var isCompleted: Bool {
        get { status == .done }
        set {
            status = newValue ? .done : .todo
            completedAt = newValue ? (completedAt ?? Date()) : nil
        }
    }

    init(
        id: UUID = UUID(),
        title: String,
        notes: String? = nil,
        dueDate: Date? = nil,
        category: String? = nil,
        status: TaskStatus = .todo,
        isArchived: Bool = false,
        completedAt: Date? = nil,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.notes = notes
        self.dueDate = dueDate
        self.category = category
        self.status = status
        self.isArchived = isArchived
        self.completedAt = status == .done ? (completedAt ?? Date()) : nil
        self.createdAt = createdAt
    }

    private enum CodingKeys: String, CodingKey {
        case id, title, notes, dueDate, category, status, isArchived, completedAt, createdAt, isCompleted
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(UUID.self, forKey: .id)
        title = try container.decode(String.self, forKey: .title)
        notes = try container.decodeIfPresent(String.self, forKey: .notes)
        dueDate = try container.decodeIfPresent(Date.self, forKey: .dueDate)
        category = try container.decodeIfPresent(String.self, forKey: .category)
        createdAt = try container.decodeIfPresent(Date.self, forKey: .createdAt) ?? Date()

        if let decodedStatus = try container.decodeIfPresent(TaskStatus.self, forKey: .status) {
            status = decodedStatus
        } else {
            let legacyCompleted = try container.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
            status = legacyCompleted ? .done : .todo
        }

        isArchived = try container.decodeIfPresent(Bool.self, forKey: .isArchived) ?? false
        completedAt = try container.decodeIfPresent(Date.self, forKey: .completedAt)
            ?? (status == .done ? createdAt : nil)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(id, forKey: .id)
        try container.encode(title, forKey: .title)
        try container.encodeIfPresent(notes, forKey: .notes)
        try container.encodeIfPresent(dueDate, forKey: .dueDate)
        try container.encodeIfPresent(category, forKey: .category)
        try container.encode(status, forKey: .status)
        try container.encode(isArchived, forKey: .isArchived)
        try container.encodeIfPresent(completedAt, forKey: .completedAt)
        try container.encode(createdAt, forKey: .createdAt)
    }
}
