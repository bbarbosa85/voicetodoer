import Foundation

/// Representa uma tarefa salva localmente no dispositivo.
struct TodoTask: Identifiable, Codable, Sendable, Equatable {
    let id: UUID
    var title: String
    var dueDate: Date?
    var category: String?
    var isCompleted: Bool
    let createdAt: Date

    init(
        id: UUID = UUID(),
        title: String,
        dueDate: Date? = nil,
        category: String? = nil,
        isCompleted: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.dueDate = dueDate
        self.category = category
        self.isCompleted = isCompleted
        self.createdAt = createdAt
    }
}
