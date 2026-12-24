import SwiftUI

/// Shared menu items used by both right-click `.contextMenu` and the row's `...` button.
struct TaskMenuItems: View {
    let task: TodoTask
    let store: TaskStore
    let onEdit: () -> Void
    let onEditNote: () -> Void
    let onScheduleCustomDate: () -> Void

    var body: some View {
        Button(action: onEdit) {
            Label("Edit Task", systemImage: "pencil")
        }
        Button(action: onEditNote) {
            Label(task.notes == nil ? "Add Note..." : "Edit Note...", systemImage: "note.text")
        }
        Divider()
        if task.status != .todo {
            Button {
                store.setStatus(.todo, for: task.id)
            } label: {
                Label("Move to To Do", systemImage: "tray.full")
            }
        }
        if task.status != .doing {
            Button {
                store.setStatus(.doing, for: task.id)
            } label: {
                Label("Move to Doing", systemImage: "bolt.fill")
            }
        }
        if task.status != .done {
            Button {
                store.setStatus(.done, for: task.id)
            } label: {
                Label("Mark as Done", systemImage: "checkmark.circle")
            }
        }
        Divider()
        Menu {
            Button {
                store.setDueDate(Calendar.current.startOfDay(for: Date()), for: task.id)
            } label: {
                Label("Today", systemImage: "sun.max")
            }
            Button {
                let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: Date()))
                store.setDueDate(tomorrow, for: task.id)
            } label: {
                Label("Tomorrow", systemImage: "sunrise")
            }
            Button {
                let nextWeek = Calendar.current.date(byAdding: .day, value: 7, to: Calendar.current.startOfDay(for: Date()))
                store.setDueDate(nextWeek, for: task.id)
            } label: {
                Label("Next Week", systemImage: "calendar")
            }
            Button(action: onScheduleCustomDate) {
                Label("Choose Date...", systemImage: "calendar.badge.plus")
            }
            if task.dueDate != nil {
                Divider()
                Button {
                    store.setDueDate(nil, for: task.id)
                } label: {
                    Label("Remove Date", systemImage: "xmark.circle")
                }
            }
        } label: {
            Label("Schedule", systemImage: "calendar")
        }
        Divider()
        Button {
            store.archiveTask(task.id)
        } label: {
            Label("Archive", systemImage: "archivebox")
        }
        Button(role: .destructive) {
            store.delete(task)
        } label: {
            Label("Delete Task", systemImage: "trash")
        }
    }
}

/// Reusable right-click context menu for tasks in both List and Kanban views.
struct TaskContextMenuModifier: ViewModifier {
    let task: TodoTask
    let store: TaskStore
    let onEdit: () -> Void
    let onEditNote: () -> Void
    let onScheduleCustomDate: () -> Void

    func body(content: Content) -> some View {
        content.contextMenu {
            TaskMenuItems(
                task: task,
                store: store,
                onEdit: onEdit,
                onEditNote: onEditNote,
                onScheduleCustomDate: onScheduleCustomDate
            )
        }
    }
}

extension View {
    func taskContextMenu(
        for task: TodoTask,
        store: TaskStore,
        onEdit: @escaping () -> Void,
        onEditNote: @escaping () -> Void = {},
        onScheduleCustomDate: @escaping () -> Void
    ) -> some View {
        modifier(
            TaskContextMenuModifier(
                task: task,
                store: store,
                onEdit: onEdit,
                onEditNote: onEditNote,
                onScheduleCustomDate: onScheduleCustomDate
            )
        )
    }
}
