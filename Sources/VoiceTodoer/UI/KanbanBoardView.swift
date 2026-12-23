import SwiftUI

/// Compact 3-column Kanban board (To Do | Doing | Done) with drag-and-drop and Today/All filter.
struct KanbanBoardView: View {
    enum ScopeFilter: String, CaseIterable, Identifiable {
        case today = "Today"
        case all = "All"

        var id: String { rawValue }
    }

    @Bindable var store: TaskStore
    let onEdit: (TodoTask) -> Void

    @State private var scopeFilter: ScopeFilter = .today
    @State private var targetedStatus: TaskStatus?
    @State private var hoveredTaskID: UUID?
    @State private var draggingTaskID: UUID?
    @State private var dropTargetTaskID: UUID?
    @State private var schedulingTask: TodoTask?
    @State private var contextScheduleDate: Date = Calendar.current.startOfDay(for: Date())

    var body: some View {
        VStack(spacing: 10) {
            // Board filter bar (Today | All)
            HStack {
                Text("Drag cards between columns")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                scopePillBar
            }

            // 3 Columns: To Do, Doing, Done
            HStack(alignment: .top, spacing: 10) {
                kanbanColumn(
                    title: "To Do",
                    status: .todo,
                    tint: .blue,
                    tasks: filteredTasks(for: .todo)
                )
                kanbanColumn(
                    title: "Doing",
                    status: .doing,
                    tint: .orange,
                    tasks: filteredTasks(for: .doing)
                )
                kanbanColumn(
                    title: "Done",
                    status: .done,
                    tint: .green,
                    tasks: filteredTasks(for: .done)
                )
            }
        }
        .padding(12)
        .popover(item: $schedulingTask, arrowEdge: .trailing) { task in
            VStack(spacing: 10) {
                DatePicker(
                    "Schedule Date",
                    selection: $contextScheduleDate,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()

                HStack {
                    Button("Cancel") {
                        schedulingTask = nil
                    }
                    .controlSize(.small)
                    Spacer()
                    Button("Save") {
                        store.setDueDate(Calendar.current.startOfDay(for: contextScheduleDate), for: task.id)
                        schedulingTask = nil
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(12)
        }
    }

    private var scopePillBar: some View {
        HStack(spacing: 2) {
            ForEach(ScopeFilter.allCases) { filter in
                let isSelected = scopeFilter == filter
                Button {
                    scopeFilter = filter
                } label: {
                    Text(filter.rawValue)
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? .primary : .secondary)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(
                            Capsule()
                                .fill(isSelected ? Color.primary.opacity(0.16) : Color.clear)
                        )
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.24))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func kanbanColumn(
        title: String,
        status: TaskStatus,
        tint: Color,
        tasks: [TodoTask]
    ) -> some View {
        let isTargeted = (targetedStatus == status) && (dropTargetTaskID == nil)

        VStack(alignment: .leading, spacing: 8) {
            // Column header
            HStack(spacing: 6) {
                Circle()
                    .fill(tint)
                    .frame(width: 8, height: 8)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                Spacer()
                Text("\(tasks.count)")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 1)
                    .background(Capsule().fill(Color.primary.opacity(0.08)))
            }
            .padding(.horizontal, 2)

            Divider()

            if tasks.isEmpty {
                VStack {
                    Text(isTargeted ? "Drop here" : "Empty")
                        .font(.caption)
                        .foregroundStyle(isTargeted ? tint : .secondary.opacity(0.7))
                }
                .frame(maxWidth: .infinity, minHeight: 240)
                .background(
                    RoundedRectangle(cornerRadius: 8)
                        .strokeBorder(
                            isTargeted ? tint.opacity(0.7) : Color.primary.opacity(0.06),
                            style: StrokeStyle(lineWidth: 1, dash: [4])
                        )
                )
            } else {
                ScrollView {
                    VStack(spacing: 7) {
                        ForEach(tasks) { task in
                            kanbanCard(task: task, columnTint: tint)
                        }
                    }
                }
                .frame(minHeight: 240, maxHeight: 340)
            }
        }
        .padding(8)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    status == .doing
                        ? Color.orange.opacity(isTargeted ? 0.14 : 0.06)
                        : Color.primary.opacity(isTargeted ? 0.08 : 0.035)
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(
                    isTargeted ? tint.opacity(0.8) : (status == .doing ? Color.orange.opacity(0.22) : Color.primary.opacity(0.08)),
                    lineWidth: isTargeted ? 1.5 : 1
                )
        )
        .dropDestination(for: String.self) { items, _ in
            guard let idString = items.first, let uuid = UUID(uuidString: idString) else {
                return false
            }
            withAnimation(.snappy(duration: 0.24)) {
                store.setStatus(status, for: uuid)
            }
            return true
        } isTargeted: { hovering in
            targetedStatus = hovering ? status : (targetedStatus == status ? nil : targetedStatus)
        }
    }

    @ViewBuilder
    private func kanbanCard(task: TodoTask, columnTint: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(task.title)
                .font(.system(size: 12.5))
                .strikethrough(task.status == .done)
                .foregroundStyle(task.status == .done ? .secondary : .primary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)

            HStack(spacing: 5) {
                // Status chip colored to match its tab
                Text(statusChipLabel(for: task.status))
                    .font(.system(size: 9.5, weight: .medium))
                    .foregroundStyle(columnTint)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(columnTint.opacity(0.16)))

                // Scheduled date chip (Today = gray, other dates = orange)
                if let dueDate = task.dueDate, task.status != .done {
                    kanbanDateChip(for: dueDate)
                }

                Spacer()
            }
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .fill((hoveredTaskID == task.id && draggingTaskID == nil) ? Color.primary.opacity(0.09) : Color.black.opacity(0.24))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .strokeBorder(
                    (hoveredTaskID == task.id && draggingTaskID == nil) ? Color.primary.opacity(0.25) : Color.primary.opacity(0.09),
                    lineWidth: 1
                )
        )
        .overlay(alignment: isMovingDown(onto: task.id) ? .bottom : .top) {
            if dropTargetTaskID == task.id && draggingTaskID != task.id {
                DropInsertionLine()
                    .offset(y: isMovingDown(onto: task.id) ? 4 : -4)
            }
        }
        .onHover { hovering in
            hoveredTaskID = hovering ? task.id : (hoveredTaskID == task.id ? nil : hoveredTaskID)
        }
        .onDrag {
            draggingTaskID = task.id
            return NSItemProvider(object: task.id.uuidString as NSString)
        } preview: {
            Text(task.title)
                .font(.system(size: 12, weight: .medium))
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 8).fill(Color(nsColor: .controlBackgroundColor)))
        }
        .dropDestination(for: String.self) { items, _ in
            defer {
                draggingTaskID = nil
                dropTargetTaskID = nil
            }
            guard let idString = items.first, let draggedID = UUID(uuidString: idString) else {
                return false
            }
            withAnimation(.snappy(duration: 0.24)) {
                store.moveTask(id: draggedID, before: task.id, status: task.status)
            }
            return true
        } isTargeted: { hovering in
            dropTargetTaskID = hovering ? task.id : (dropTargetTaskID == task.id ? nil : dropTargetTaskID)
        }
        .contextMenu {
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
                Button {
                    contextScheduleDate = task.dueDate ?? Calendar.current.startOfDay(for: Date())
                    schedulingTask = task
                } label: {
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
            Button {
                onEdit(task)
            } label: {
                Label("Edit Task", systemImage: "pencil")
            }
            Divider()
            Button(role: .destructive) {
                store.delete(task)
            } label: {
                Label("Delete Task", systemImage: "trash")
            }
        }
    }

    @ViewBuilder
    private func kanbanDateChip(for dueDate: Date) -> some View {
        let isToday = Calendar.current.isDateInToday(dueDate)
        let textColor: Color = isToday ? .secondary : .orange
        let bgColor: Color = isToday ? Color.primary.opacity(0.08) : Color.orange.opacity(0.16)
        Text(formatDueDate(dueDate))
            .font(.system(size: 9.5, weight: .medium))
            .foregroundStyle(textColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(Capsule().fill(bgColor))
    }

    private func filteredTasks(for status: TaskStatus) -> [TodoTask] {
        let base = store.tasks.filter { $0.status == status }
        switch scopeFilter {
        case .all:
            return base
        case .today:
            let calendar = Calendar.current
            return base.filter { task in
                if task.status == .done {
                    let doneDate = task.completedAt ?? task.createdAt
                    return calendar.isDateInToday(doneDate)
                }
                if let due = task.dueDate {
                    return calendar.isDateInToday(due)
                }
                return task.status == .doing
            }
        }
    }

    private func statusChipLabel(for status: TaskStatus) -> String {
        switch status {
        case .todo: return "To Do"
        case .doing: return "Doing"
        case .done: return "Done"
        }
    }

    private func isMovingDown(onto targetID: UUID) -> Bool {
        guard let draggingTaskID,
              let fromIndex = store.tasks.firstIndex(where: { $0.id == draggingTaskID }),
              let toIndex = store.tasks.firstIndex(where: { $0.id == targetID }) else {
            return false
        }
        return fromIndex < toIndex
    }

    private func formatDueDate(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.day().month(.abbreviated))
    }
}
