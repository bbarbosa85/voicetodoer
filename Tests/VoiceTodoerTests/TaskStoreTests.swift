import Foundation
import Testing
@testable import VoiceTodoer

@MainActor
@Suite("TaskStore Tests")
struct TaskStoreTests {
    private func makeTempStore() -> (TaskStore, URL) {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("VoiceTodoerTests-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        let url = tempDir.appendingPathComponent("tasks.json")
        return (TaskStore(storageURL: url), url)
    }

    @Test("Add, update, toggle, and delete tasks")
    func crudLifecycle() throws {
        let (store, url) = makeTempStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        store.addTask(title: "  Buy coffee  ")
        #expect(store.todoTasks.count == 1)
        #expect(store.todoTasks.first?.title == "Buy coffee")

        let task = try #require(store.todoTasks.first)
        store.updateTask(task, title: "Buy espresso beans", dueDate: nil, category: "Personal")
        #expect(store.todoTasks.first?.title == "Buy espresso beans")

        store.toggle(task)
        #expect(store.todoTasks.isEmpty)
        #expect(store.doneTasks.count == 1)
        #expect(store.doneTasks.first?.completedAt != nil)

        store.delete(task)
        #expect(store.tasks.isEmpty)
    }

    @Test("Move task downward to last position and upward to first position")
    func reorderTasks() {
        let (store, url) = makeTempStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let a = TodoTask(title: "A")
        let b = TodoTask(title: "B")
        let c = TodoTask(title: "C")
        store.addTasks([a, b, c])

        // Move first (A) onto last (C) -> [B, C, A]
        store.moveTask(id: a.id, before: c.id)
        #expect(store.tasks.map(\.title) == ["B", "C", "A"])

        // Move last (A) onto first (B) -> [A, B, C]
        store.moveTask(id: a.id, before: b.id)
        #expect(store.tasks.map(\.title) == ["A", "B", "C"])
    }

    @Test("Prune expired Done tasks older than retention days")
    func pruneExpiredDone() {
        let (store, url) = makeTempStore()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        let oldDate = Calendar.current.date(byAdding: .day, value: -5, to: Date())!
        let recentDate = Date()

        let oldDone = TodoTask(title: "Old", status: .done, completedAt: oldDate)
        let recentDone = TodoTask(title: "Recent", status: .done, completedAt: recentDate)
        let activeTodo = TodoTask(title: "Active", status: .todo)
        store.addTasks([oldDone, recentDone, activeTodo])

        store.pruneExpiredDoneTasks(olderThanDays: 2)
        #expect(store.tasks.map(\.title) == ["Recent", "Active"])
    }

    @Test("Decode legacy TodoTask JSON with isCompleted")
    func legacyDecoding() throws {
        let json = """
        [{"id":"46DE4BD1-FA9C-468C-B729-0347D78764FE","title":"Legacy","isCompleted":true,"createdAt":0}]
        """
        let data = try #require(json.data(using: .utf8))
        let decoded = try JSONDecoder().decode([TodoTask].self, from: data)
        #expect(decoded.count == 1)
        #expect(decoded.first?.status == .done)
        #expect(decoded.first?.isCompleted == true)
    }
}
