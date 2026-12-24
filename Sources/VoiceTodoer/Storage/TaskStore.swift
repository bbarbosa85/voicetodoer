import Foundation
import Observation

/// Stores and persists tasks locally in JSON (no cloud or account).
@MainActor
@Observable
final class TaskStore {
    private(set) var tasks: [TodoTask] = []
    private let fileURL: URL

    init(storageURL: URL? = nil) {
        if let storageURL {
            self.fileURL = storageURL
        } else {
            let appSupport = FileManager.default.urls(
                for: .applicationSupportDirectory,
                in: .userDomainMask
            ).first ?? FileManager.default.temporaryDirectory

            let folder = appSupport.appendingPathComponent("VoiceTodoer", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            self.fileURL = folder.appendingPathComponent("tasks.json")
        }
        load()
    }

    var todoTasks: [TodoTask] {
        tasks.filter { !$0.isArchived && $0.status == .todo }
    }

    var doingTasks: [TodoTask] {
        tasks.filter { !$0.isArchived && $0.status == .doing }
    }

    /// All active (non-done, non-archived) tasks for the Menu Bar badge counter.
    var activeTasks: [TodoTask] {
        tasks.filter { !$0.isArchived && $0.status != .done }
    }

    var scheduledTasks: [TodoTask] {
        tasks
            .filter { !$0.isArchived && $0.status != .done && $0.dueDate != nil }
            .sorted { ($0.dueDate ?? .distantFuture) < ($1.dueDate ?? .distantFuture) }
    }

    var doneTasks: [TodoTask] {
        tasks.filter { !$0.isArchived && $0.status == .done }
    }

    var archivedTasks: [TodoTask] {
        tasks.filter { $0.isArchived }
    }

    func addTasks(_ newTasks: [TodoTask]) {
        guard !newTasks.isEmpty else { return }
        tasks.insert(contentsOf: newTasks, at: 0)
        save()
    }

    func addTask(title: String, dueDate: Date? = nil, category: String? = nil, status: TaskStatus = .todo) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        addTasks([TodoTask(title: trimmed, dueDate: dueDate, category: category, status: status)])
    }

    func updateTask(_ task: TodoTask, title: String, dueDate: Date? = nil, category: String? = nil) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let index = tasks.firstIndex(where: { $0.id == task.id }) else { return }
        tasks[index].title = trimmed
        tasks[index].dueDate = dueDate
        tasks[index].category = category
        save()
    }

    func setStatus(_ status: TaskStatus, for taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        let previousStatus = tasks[index].status
        guard previousStatus != status else { return }
        tasks[index].status = status
        tasks[index].completedAt = (status == .done) ? Date() : nil
        save()
        if status == .done {
            SoundEffectService.playTaskCompleted()
        } else if previousStatus == .todo && status == .doing {
            SoundEffectService.playTaskToDoing()
        } else if previousStatus == .doing && status == .todo {
            SoundEffectService.playTaskMoved()
        }
    }

    func moveTask(id draggedID: UUID, before targetID: UUID, status: TaskStatus? = nil) {
        guard draggedID != targetID,
              let fromIndex = tasks.firstIndex(where: { $0.id == draggedID }),
              let originalTargetIndex = tasks.firstIndex(where: { $0.id == targetID }) else { return }

        let isMovingDown = fromIndex < originalTargetIndex
        let previousStatus = tasks[fromIndex].status
        var item = tasks.remove(at: fromIndex)

        if let status, status != previousStatus {
            item.status = status
            item.completedAt = (status == .done) ? Date() : nil
            if status == .done {
                SoundEffectService.playTaskCompleted()
            } else if previousStatus == .todo && status == .doing {
                SoundEffectService.playTaskToDoing()
            } else if previousStatus == .doing && status == .todo {
                SoundEffectService.playTaskMoved()
            }
        }

        if let toIndex = tasks.firstIndex(where: { $0.id == targetID }) {
            tasks.insert(item, at: isMovingDown ? toIndex + 1 : toIndex)
        } else {
            tasks.append(item)
        }
        save()
    }

    func toggle(_ task: TodoTask) {
        let nextStatus: TaskStatus = (task.status == .done) ? .todo : .done
        setStatus(nextStatus, for: task.id)
    }

    func setNotes(_ notes: String?, for taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        let trimmed = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        tasks[index].notes = (trimmed?.isEmpty == false) ? trimmed : nil
        save()
    }

    func setDueDate(_ dueDate: Date?, for taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].dueDate = dueDate
        save()
    }

    func delete(_ task: TodoTask) {
        tasks.removeAll { $0.id == task.id }
        save()
        SoundEffectService.playTaskDeleted()
    }

    func clearDone() {
        tasks.removeAll { !$0.isArchived && $0.status == .done }
        save()
    }

    func archiveTask(_ taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].isArchived = true
        save()
    }

    func unarchiveTask(_ taskID: UUID) {
        guard let index = tasks.firstIndex(where: { $0.id == taskID }) else { return }
        tasks[index].isArchived = false
        save()
    }

    func clearArchived() {
        tasks.removeAll { $0.isArchived }
        save()
    }

    /// Removes Done tasks older than `days` (if `days > 0`).
    func pruneExpiredDoneTasks(olderThanDays days: Int) {
        guard days > 0 else { return }
        guard let cutoff = Calendar.current.date(byAdding: .day, value: -days, to: Date()) else { return }
        let before = tasks.count
        tasks.removeAll { task in
            guard task.status == .done else { return false }
            let doneDate = task.completedAt ?? task.createdAt
            return doneDate < cutoff
        }
        if tasks.count != before {
            save()
        }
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
