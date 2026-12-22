import Foundation
import Observation

/// Armazena e persiste tarefas localmente em JSON (sem nuvem ou conta).
@MainActor
@Observable
final class TaskStore {
    private(set) var tasks: [TodoTask] = []
    private let fileURL: URL

    init() {
        let appSupport = FileManager.default.urls(
            for: .applicationSupportDirectory,
            in: .userDomainMask
        ).first ?? FileManager.default.temporaryDirectory

        let folder = appSupport.appendingPathComponent("VoiceTodoer", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        self.fileURL = folder.appendingPathComponent("tasks.json")
        load()
    }

    var pendingTasks: [TodoTask] {
        tasks.filter { !$0.isCompleted }
    }

    var completedTasks: [TodoTask] {
        tasks.filter { $0.isCompleted }
    }

    func addTasks(_ newTasks: [TodoTask]) {
        guard !newTasks.isEmpty else { return }
        tasks.insert(contentsOf: newTasks, at: 0)
        save()
    }

    func addTask(title: String, dueDate: Date? = nil, category: String? = nil) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        addTasks([TodoTask(title: trimmed, dueDate: dueDate, category: category)])
    }

    func toggle(_ task: TodoTask) {
        guard let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].isCompleted.toggle()
        save()
    }

    func delete(_ task: TodoTask) {
        tasks.removeAll { $0.id == task.id }
        save()
    }

    func clearCompleted() {
        tasks.removeAll { $0.isCompleted }
        save()
    }

    private func load() {
        guard let data = try? Data(contentsOf: fileURL) else { return }
        if let decoded = try? JSONDecoder().decode([TodoTask].self, from: data) {
            tasks = decoded
        }
    }

    private func save() {
        guard let data = try? JSONEncoder().encode(tasks) else { return }
        try? data.write(to: fileURL, options: .atomic)
    }
}
