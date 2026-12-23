import AppKit
import SwiftUI

/// Sidebar tabs for the Menu Bar popover.
enum TaskTab: String, CaseIterable, Identifiable {
    case todo = "To Do"
    case doing = "Doing"
    case scheduled = "Scheduled"
    case done = "Done"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .todo: return "tray.full"
        case .doing: return "bolt.fill"
        case .scheduled: return "calendar"
        case .done: return "checkmark.circle"
        }
    }

    var tintColor: Color {
        switch self {
        case .todo: return .blue
        case .doing: return .orange
        case .scheduled: return .red
        case .done: return .green
        }
    }
}

enum WorkspaceDisplayMode: String, CaseIterable, Identifiable {
    case list = "List"
    case kanban = "Kanban"

    var id: String { rawValue }
}

/// Main content displayed when clicking the Menu Bar icon.
struct MenuBarContentView: View {
    @Bindable var store: TaskStore
    @Bindable var speechService: SpeechCaptureService
    let parserService: LocalTaskParserService
    @Bindable var settings: AppSettings
    @Bindable var coordinator: PopoverCoordinator

    enum ScheduledDisplayMode: String, CaseIterable, Identifiable {
        case list = "List"
        case calendar = "Calendar"

        var id: String { rawValue }
    }

    enum ComposerDatePreset: Equatable {
        case today
        case tomorrow
        case nextWeek
        case custom(Date)
        case none

        var label: String {
            switch self {
            case .today: return "Today"
            case .tomorrow: return "Tomorrow"
            case .nextWeek: return "Next Week"
            case .custom(let date):
                if Calendar.current.isDateInToday(date) { return "Today" }
                if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
                return date.formatted(.dateTime.day().month(.abbreviated))
            case .none: return "No date"
            }
        }

        func resolvedDate() -> Date? {
            let calendar = Calendar.current
            let startOfToday = calendar.startOfDay(for: Date())
            switch self {
            case .today: return startOfToday
            case .tomorrow: return calendar.date(byAdding: .day, value: 1, to: startOfToday)
            case .nextWeek: return calendar.date(byAdding: .day, value: 7, to: startOfToday)
            case .custom(let date): return calendar.startOfDay(for: date)
            case .none: return nil
            }
        }
    }

    @State private var workspaceMode: WorkspaceDisplayMode = .list
    @State private var selectedTab: TaskTab = .todo
    @State private var hoveredTab: TaskTab?
    @State private var hoveredTaskID: UUID?
    @State private var draggingTaskID: UUID?
    @State private var dropTargetTaskID: UUID?
    @State private var scheduledDisplayMode: ScheduledDisplayMode = .list
    @State private var selectedCalendarDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var isSettingsMode = false
    @State private var isComposerMode = false
    @State private var schedulingTask: TodoTask?
    @State private var contextScheduleDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var usedDictationInComposer = false
    @State private var editingTask: TodoTask?
    @State private var draftText = ""
    @State private var dictationBaseText = ""
    @State private var composerDatePreset: ComposerDatePreset = .today
    @State private var showCustomDatePopover = false
    @State private var customPickerDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var pendingReviewTasks: [TodoTask] = []
    @State private var isReviewingTasks = false
    @State private var isProcessing = false
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            // Top bar: Title + Centered List/Kanban Pill + Settings dropdown
            HStack {
                HStack(spacing: 6) {
                    Text("VoiceTodoer")
                        .font(.headline)
                    if let subtitle = headerSubtitle {
                        Text("/")
                            .font(.subheadline)
                            .foregroundStyle(.tertiary)
                        Text(subtitle)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if !isComposerMode && !isSettingsMode {
                    workspacePillBar
                    Spacer()
                }
                if isSettingsMode {
                    if settings.hasCompletedOnboarding {
                        Button {
                            isSettingsMode = false
                        } label: {
                            HStack(spacing: 4) {
                                Image(systemName: "chevron.left")
                                    .font(.system(size: 11, weight: .semibold))
                                Text("Back")
                                    .font(.system(size: 12, weight: .medium))
                            }
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                        .keyboardShortcut(.escape, modifiers: [])
                    }
                } else {
                    Menu {
                        Button("Preferences & Language...") {
                            closeComposer()
                            isSettingsMode = true
                        }
                        Button("Clear Done") {
                            store.clearDone()
                        }
                        .disabled(store.doneTasks.isEmpty)
                        Divider()
                        Button("Quit VoiceTodoer") {
                            NSApp.terminate(nil)
                        }
                    } label: {
                        Image(systemName: "gearshape")
                            .font(.system(size: 13))
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("Settings & Options")
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 10)

            Divider()

            if isSettingsMode {
                PreferencesContentView(
                    settings: settings,
                    isFirstRun: !settings.hasCompletedOnboarding,
                    onClose: {
                        isSettingsMode = false
                    },
                    onRetentionChanged: {
                        store.pruneExpiredDoneTasks(olderThanDays: settings.doneRetentionDays)
                    }
                )
            } else if isComposerMode {
                if isReviewingTasks {
                    fullBalloonReview
                } else {
                    // Full-balloon composer for typing or dictating
                    fullBalloonComposer
                }
            } else {
                if workspaceMode == .kanban {
                    // Kanban mode: hides sidebar so the 3 columns take the full width
                    KanbanBoardView(store: store) { task in
                        startEditing(task)
                    }
                } else {
                    // List mode: macOS-style inset sidebar + Task list
                    HStack(alignment: .top, spacing: 0) {
                        sidebar
                            .padding(.leading, 10)
                            .padding(.vertical, 10)
                        mainContent
                    }
                }

                Divider()

                // Footer: Action buttons on bottom-right
                HStack(spacing: 8) {
                    Text("Shortcuts: ⌥Z Voice · ⌥X Text")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button {
                        openComposer(startDictating: false)
                    } label: {
                        Label("New", systemImage: "plus")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        openComposer(startDictating: true)
                    } label: {
                        Label("Dictate (⌥Z)", systemImage: "mic.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .frame(width: (!isComposerMode && !isSettingsMode) ? 640 : 520)
        .onAppear {
            handleCoordinatorLaunch()
        }
        .onChange(of: coordinator.launchToken) { _, _ in
            handleCoordinatorLaunch()
        }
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

    // MARK: - Top Bar Workspace Mode Pill (List | Kanban)

    private var workspacePillBar: some View {
        HStack(spacing: 2) {
            ForEach(WorkspaceDisplayMode.allCases) { mode in
                let isSelected = workspaceMode == mode
                Button {
                    workspaceMode = mode
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: mode == .list ? "list.bullet" : "rectangle.split.3x1")
                            .font(.system(size: 11, weight: .medium))
                        Text(mode.rawValue)
                            .font(.system(size: 11.5, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 11)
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
        .padding(3)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.24))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Sidebar (macOS floating inset panel, 100% clickable rows)

    private var sidebar: some View {
        VStack(alignment: .leading, spacing: 4) {
            ForEach(TaskTab.allCases) { tab in
                let count = tasks(for: tab).count
                let isSelected = selectedTab == tab
                let isHovered = hoveredTab == tab
                Button {
                    selectedTab = tab
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: tab.icon)
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(isSelected ? .white : tab.tintColor)
                            .frame(width: 18, height: 18)
                        Text(tab.rawValue)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                            .foregroundStyle(isSelected ? .white : .primary)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        Spacer(minLength: 4)
                        if count > 0 {
                            Text("\(count)")
                                .font(.caption2.weight(.semibold))
                                .foregroundStyle(isSelected ? .white : .secondary)
                                .padding(.horizontal, 6)
                                .padding(.vertical, 1)
                                .background(
                                    Capsule()
                                        .fill(isSelected ? Color.white.opacity(0.22) : Color.primary.opacity(0.08))
                                )
                        }
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .fill(
                                isSelected
                                    ? Color.accentColor
                                    : (isHovered ? Color.primary.opacity(0.07) : Color.clear)
                            )
                    )
                    .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
                .buttonStyle(.plain)
                .onHover { hovering in
                    hoveredTab = hovering ? tab : (hoveredTab == tab ? nil : hoveredTab)
                }
            }
            Spacer()
        }
        .padding(8)
        .frame(width: 168)
        .frame(minHeight: 240)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.black.opacity(0.22))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Main Content

    private var mainContent: some View {
        VStack(alignment: .leading, spacing: 10) {
            if selectedTab == .scheduled {
                HStack {
                    Spacer()
                    scheduledPillTabBar
                    Spacer()
                }
            }

            if selectedTab == .scheduled && scheduledDisplayMode == .calendar {
                VStack(alignment: .leading, spacing: 10) {
                    ScheduledCalendarView(
                        scheduledTasks: store.scheduledTasks,
                        selectedDate: $selectedCalendarDate
                    )

                    let dayTasks = scheduledTasks(on: selectedCalendarDate)
                    if dayTasks.isEmpty {
                        Text("No tasks scheduled for \(formatDueDate(selectedCalendarDate)).")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .frame(maxWidth: .infinity, alignment: .center)
                            .padding(.vertical, 8)
                    } else if dayTasks.count <= 3 {
                        taskRows(dayTasks)
                    } else {
                        ScrollView {
                            taskRows(dayTasks)
                        }
                        .frame(height: 130)
                    }
                }
                .transaction { $0.animation = nil }
            } else if selectedTab == .scheduled {
                scheduledGroupedList
            } else {
                let displayed = tasks(for: selectedTab)
                if displayed.isEmpty {
                    VStack(spacing: 6) {
                        Text(emptyMessage(for: selectedTab))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 200)
                    .padding(.horizontal, 12)
                } else if displayed.count <= 5 {
                    taskRows(displayed)
                        .frame(minHeight: 200, alignment: .top)
                } else {
                    ScrollView {
                        taskRows(displayed)
                    }
                    .frame(height: 250)
                }
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .topLeading)
    }

    // MARK: - Scheduled Floating Pill Tab Bar (Centered)

    private var scheduledPillTabBar: some View {
        HStack(spacing: 2) {
            ForEach(ScheduledDisplayMode.allCases) { mode in
                let isSelected = scheduledDisplayMode == mode
                Button {
                    scheduledDisplayMode = mode
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: mode == .list ? "list.bullet" : "calendar")
                            .font(.system(size: 11, weight: .medium))
                        Text(mode.rawValue)
                            .font(.system(size: 12, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(isSelected ? Color.primary.opacity(0.16) : Color.clear)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(3)
        .background(
            Capsule()
                .fill(Color.black.opacity(0.24))
        )
        .overlay(
            Capsule()
                .strokeBorder(Color.primary.opacity(0.1), lineWidth: 1)
        )
    }

    // MARK: - Full-Balloon Composer (Centered & Styled)

    private var fullBalloonComposer: some View {
        VStack {
            Spacer(minLength: 12)

            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Button {
                        toggleDictation()
                    } label: {
                        Label(
                            speechService.isRecording ? "Stop dictation" : "Dictate",
                            systemImage: speechService.isRecording ? "stop.circle.fill" : "mic.fill"
                        )
                        .font(.system(size: 12, weight: .medium))
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(speechService.isRecording ? .red : .accentColor)
                    .controlSize(.small)

                    if speechService.isRecording {
                        Text("Listening locally...")
                            .font(.caption)
                            .foregroundStyle(.red)
                        Spacer()
                        Text(formatTimer(speechService.elapsedSeconds, max: SpeechCaptureService.maxDurationSeconds))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(speechService.elapsedSeconds >= 50 ? .orange : .secondary)
                    } else {
                        Text("Type a task or use mic to split multiple tasks")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                        Spacer()
                    }
                }

                if speechService.isRecording {
                    ProgressView(
                        value: Double(speechService.elapsedSeconds),
                        total: Double(SpeechCaptureService.maxDurationSeconds)
                    )
                    .progressViewStyle(.linear)
                    .tint(speechService.elapsedSeconds >= 50 ? .orange : .accentColor)
                }

                TextField(
                    editingTask == nil
                        ? "What needs to be done?"
                        : "Edit task...",
                    text: $draftText,
                    axis: .vertical
                )
                .textFieldStyle(.plain)
                .font(.system(size: 14))
                .lineLimit(2...5)
                .padding(12)
                .background(
                    RoundedRectangle(cornerRadius: 10)
                        .fill(Color.primary.opacity(0.05))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(
                            isInputFocused ? Color.accentColor.opacity(0.6) : Color.primary.opacity(0.12),
                            lineWidth: 1
                        )
                )
                .focused($isInputFocused)
                .onChange(of: speechService.transcript) { _, newValue in
                    if speechService.isRecording && !newValue.isEmpty {
                        draftText = newValue
                    }
                }
                .onSubmit {
                    submitComposer()
                }

                if let error = speechService.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }

                HStack {
                    composerDateDropdown
                    Spacer()
                    Button(speechService.isRecording ? "Stop (Esc)" : "Cancel") {
                        if speechService.isRecording {
                            speechService.stopRecording()
                        } else {
                            closeComposer()
                        }
                    }
                    .keyboardShortcut(.escape, modifiers: [])

                    Button(isProcessing ? "Processing..." : (editingTask == nil ? "Create" : "Save")) {
                        submitComposer()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(isProcessing || draftText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
            .padding(16)
            .frame(maxWidth: 440)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            Spacer(minLength: 12)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, minHeight: 250)
    }

    // MARK: - Composer Date Dropdown (Defaults to Today)

    private var composerDateDropdown: some View {
        Menu {
            Button {
                composerDatePreset = .today
            } label: {
                Label("Today", systemImage: "sun.max")
            }

            Button {
                composerDatePreset = .tomorrow
            } label: {
                Label("Tomorrow", systemImage: "sunrise")
            }

            Button {
                composerDatePreset = .nextWeek
            } label: {
                Label("Next Week", systemImage: "calendar")
            }

            Button {
                customPickerDate = composerDatePreset.resolvedDate() ?? Calendar.current.startOfDay(for: Date())
                showCustomDatePopover = true
            } label: {
                Label("Choose Date...", systemImage: "calendar.badge.plus")
            }

            Divider()

            Button {
                composerDatePreset = .none
            } label: {
                Label("No Date", systemImage: "xmark.circle")
            }
        } label: {
            HStack(spacing: 5) {
                Image(systemName: composerDatePreset == .none ? "calendar" : "calendar.badge.clock")
                    .font(.system(size: 11))
                Text(composerDatePreset.label)
                    .font(.system(size: 12, weight: .medium))
            }
        }
        .menuStyle(.borderedButton)
        .controlSize(.small)
        .fixedSize()
        .popover(isPresented: $showCustomDatePopover, arrowEdge: .bottom) {
            VStack(spacing: 10) {
                DatePicker(
                    "Select Date",
                    selection: $customPickerDate,
                    displayedComponents: .date
                )
                .datePickerStyle(.graphical)
                .labelsHidden()

                HStack {
                    Spacer()
                    Button("Done") {
                        composerDatePreset = .custom(customPickerDate)
                        showCustomDatePopover = false
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
            }
            .padding(12)
        }
    }

    // MARK: - Review Parsed Tasks Before Confirming

    private var fullBalloonReview: some View {
        VStack {
            Spacer(minLength: 10)

            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Review & Edit Tasks (\(pendingReviewTasks.count))")
                        .font(.subheadline.bold())
                    Spacer()
                    Button {
                        pendingReviewTasks.append(TodoTask(title: ""))
                    } label: {
                        Label("Add row", systemImage: "plus")
                            .font(.caption)
                    }
                    .buttonStyle(.borderless)
                }

                ScrollView {
                    VStack(spacing: 8) {
                        ForEach($pendingReviewTasks) { $task in
                            HStack(spacing: 8) {
                                TextField("Task title...", text: $task.title)
                                    .textFieldStyle(.roundedBorder)
                                    .font(.system(size: 13))

                                if let dueDate = task.dueDate {
                                    Text(formatDueDate(dueDate))
                                        .font(.caption2)
                                        .padding(.horizontal, 6)
                                        .padding(.vertical, 3)
                                        .background(
                                            Capsule().fill(Color.accentColor.opacity(0.15))
                                        )
                                }

                                Button {
                                    pendingReviewTasks.removeAll { $0.id == task.id }
                                } label: {
                                    Image(systemName: "trash")
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                                .buttonStyle(.plain)
                                .help("Remove item")
                            }
                        }
                    }
                }
                .frame(maxHeight: 160)

                HStack {
                    Button("Back") {
                        isReviewingTasks = false
                        pendingReviewTasks = []
                    }
                    Spacer()
                    Button(speechService.isRecording ? "Stop (Esc)" : "Cancel") {
                        if speechService.isRecording {
                            speechService.stopRecording()
                        } else {
                            closeComposer()
                        }
                    }
                    .keyboardShortcut(.escape, modifiers: [])

                    Button("Confirm & Add (\(validReviewedTasks.count))") {
                        confirmReviewedTasks()
                    }
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
                    .disabled(validReviewedTasks.isEmpty)
                }
            }
            .padding(16)
            .frame(maxWidth: 440)
            .background(
                RoundedRectangle(cornerRadius: 14)
                    .fill(Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            Spacer(minLength: 10)
        }
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, minHeight: 250)
    }

    @ViewBuilder
    private func taskRows(_ displayed: [TodoTask]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(displayed) { task in
                HStack(alignment: .center, spacing: 8) {
                    Button {
                        store.toggle(task)
                    } label: {
                        Image(systemName: task.status == .done ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 16))
                            .foregroundStyle(task.status == .done ? .green : .secondary)
                    }
                    .buttonStyle(.plain)
                    .help(task.status == .done ? "Move back to To Do" : "Mark as Done")

                    VStack(alignment: .leading, spacing: 2) {
                        Text(task.title)
                            .font(.system(size: 13))
                            .strikethrough(task.isCompleted)
                            .foregroundStyle(task.isCompleted ? .secondary : .primary)
                            .fixedSize(horizontal: false, vertical: true)

                        HStack(spacing: 6) {
                            // Status chip matching tab color
                            if task.status == .doing {
                                Text("Doing")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.orange)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(Color.orange.opacity(0.16)))
                            } else if task.status == .done {
                                Text("Done")
                                    .font(.system(size: 10, weight: .medium))
                                    .foregroundStyle(.green)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 1.5)
                                    .background(Capsule().fill(Color.green.opacity(0.16)))
                            }

                            if let dueDate = task.dueDate, task.status != .done {
                                dateChip(for: dueDate)
                            }

                            if let category = task.category, !category.isEmpty {
                                Text(category)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }

                    Spacer()

                    if task.status == .todo {
                        ActionIconButton(
                            systemName: "bolt.fill",
                            tint: .orange.opacity(0.9),
                            tooltip: "Move to Doing"
                        ) {
                            store.setStatus(.doing, for: task.id)
                        }
                    } else if task.status == .doing {
                        ActionIconButton(
                            systemName: "arrow.uturn.backward",
                            tint: .blue.opacity(0.9),
                            tooltip: "Move to To Do"
                        ) {
                            store.setStatus(.todo, for: task.id)
                        }
                    }

                    ActionIconButton(
                        systemName: "pencil",
                        tint: .secondary,
                        tooltip: "Edit task"
                    ) {
                        startEditing(task)
                    }

                    ActionIconButton(
                        systemName: "trash",
                        tint: .secondary,
                        tooltip: "Delete task"
                    ) {
                        store.delete(task)
                    }
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(hoveredTaskID == task.id ? Color.primary.opacity(0.06) : Color.clear)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            hoveredTaskID == task.id ? Color.primary.opacity(0.14) : Color.clear,
                            lineWidth: 1
                        )
                )
                .overlay(alignment: isMovingDown(onto: task.id) ? .bottom : .top) {
                    if dropTargetTaskID == task.id && draggingTaskID != task.id {
                        DropInsertionLine()
                            .offset(y: isMovingDown(onto: task.id) ? 3 : -3)
                    }
                }
                .contentShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
                .onHover { hovering in
                    hoveredTaskID = hovering ? task.id : (hoveredTaskID == task.id ? nil : hoveredTaskID)
                }
                .onDrag {
                    draggingTaskID = task.id
                    return NSItemProvider(object: task.id.uuidString as NSString)
                } preview: {
                    Text(task.title)
                        .font(.system(size: 12.5, weight: .medium))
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
                    withAnimation(.snappy(duration: 0.22)) {
                        store.moveTask(id: draggedID, before: task.id)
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
                        startEditing(task)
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
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func dateChip(for dueDate: Date) -> some View {
        let isToday = Calendar.current.isDateInToday(dueDate)
        let textColor: Color = isToday ? .secondary : .orange
        let bgColor: Color = isToday ? Color.primary.opacity(0.08) : Color.orange.opacity(0.16)
        Text(formatDueDate(dueDate))
            .font(.system(size: 10, weight: .medium))
            .foregroundStyle(textColor)
            .padding(.horizontal, 6)
            .padding(.vertical, 1.5)
            .background(Capsule().fill(bgColor))
    }

    // MARK: - Scheduled Grouped List (Today, Tomorrow, Full Date)

    @ViewBuilder
    private var scheduledGroupedList: some View {
        let grouped = groupedScheduledTasks()
        if grouped.isEmpty {
            VStack(spacing: 6) {
                Text(emptyMessage(for: .scheduled))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 200)
            .padding(.horizontal, 12)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(grouped, id: \.date) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(formatScheduledSectionTitle(section.date))
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(Calendar.current.isDateInToday(section.date) ? .blue : .secondary)
                                .padding(.top, 2)

                            taskRows(section.tasks)
                        }
                    }
                }
            }
            .frame(minHeight: 180, maxHeight: 260)
        }
    }

    private func groupedScheduledTasks() -> [(date: Date, tasks: [TodoTask])] {
        let calendar = Calendar.current
        let dict = Dictionary(grouping: store.scheduledTasks) { task in
            calendar.startOfDay(for: task.dueDate ?? Date())
        }
        return dict.keys.sorted().map { date in
            (date: date, tasks: dict[date] ?? [])
        }
    }

    private func formatScheduledSectionTitle(_ date: Date) -> String {
        if Calendar.current.isDateInToday(date) { return "Today" }
        if Calendar.current.isDateInTomorrow(date) { return "Tomorrow" }
        return date.formatted(.dateTime.month(.wide).day().year())
    }

    // MARK: - Helpers

    private func tasks(for tab: TaskTab) -> [TodoTask] {
        switch tab {
        case .todo: return store.todoTasks
        case .doing: return store.doingTasks
        case .scheduled: return store.scheduledTasks
        case .done: return store.doneTasks
        }
    }

    private func emptyMessage(for tab: TaskTab) -> String {
        switch tab {
        case .todo: return "No tasks to do.\nClick + New or press ⌥Z."
        case .doing: return "Nothing in progress right now."
        case .scheduled: return "No scheduled tasks."
        case .done: return "No completed tasks yet."
        }
    }

    private func handleCoordinatorLaunch() {
        guard let mode = coordinator.pendingLaunchMode else { return }
        coordinator.pendingLaunchMode = nil

        switch mode {
        case .list:
            isSettingsMode = false
            if isComposerMode {
                closeComposer()
            }
        case .newText:
            isSettingsMode = false
            openComposer(startDictating: false)
        case .newVoice:
            isSettingsMode = false
            openComposer(startDictating: true)
        case .preferences:
            closeComposer()
            isSettingsMode = true
        }
    }

    private func openComposer(startDictating: Bool) {
        editingTask = nil
        draftText = ""
        dictationBaseText = ""
        composerDatePreset = .today
        usedDictationInComposer = startDictating
        isReviewingTasks = false
        pendingReviewTasks = []
        isProcessing = false
        isComposerMode = true

        // Garante que o TextField receba foco assim que o NSPopover terminar de abrir
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            isInputFocused = true
        }

        if startDictating {
            parserService.prewarm(localeIdentifier: settings.selectedLocaleIdentifier)
            Task {
                await speechService.startRecording(localeIdentifier: settings.selectedLocaleIdentifier)
            }
        }
    }

    private func scheduledTasks(on date: Date) -> [TodoTask] {
        store.scheduledTasks.filter { task in
            guard let dueDate = task.dueDate else { return false }
            return Calendar.current.isDate(dueDate, inSameDayAs: date)
        }
    }

    private func startEditing(_ task: TodoTask) {
        editingTask = task
        draftText = task.title
        if let due = task.dueDate {
            if Calendar.current.isDateInToday(due) {
                composerDatePreset = .today
            } else if Calendar.current.isDateInTomorrow(due) {
                composerDatePreset = .tomorrow
            } else {
                composerDatePreset = .custom(due)
            }
        } else {
            composerDatePreset = .none
        }
        usedDictationInComposer = false
        isReviewingTasks = false
        pendingReviewTasks = []
        isProcessing = false
        isComposerMode = true

        DispatchQueue.main.asyncAfter(deadline: .now() + 0.08) {
            isInputFocused = true
        }
    }

    private func toggleDictation() {
        if speechService.isRecording {
            speechService.stopRecording()
        } else {
            dictationBaseText = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
            usedDictationInComposer = true
            Task {
                await speechService.startRecording(localeIdentifier: settings.selectedLocaleIdentifier)
            }
        }
    }

    private func submitComposer() {
        let trimmed = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isProcessing else { return }

        speechService.stopRecording()

        let defaultDate = composerDatePreset.resolvedDate()

        if let editingTask {
            store.updateTask(editingTask, title: trimmed, dueDate: defaultDate, category: editingTask.category)
            closeComposer()
            return
        }

        // Etapa 2: Tanto texto digitado quanto ditado passam pela LLM local antes da revisão
        isProcessing = true
        let locale = settings.selectedLocaleIdentifier
        Task {
            let parsed = await parserService.parseTasks(from: trimmed, localeIdentifier: locale)
            // Aplica a data escolhida no dropdown quando a entrada não especificou outra data
            let withDefaultDates = parsed.map { task in
                TodoTask(
                    id: task.id,
                    title: task.title,
                    dueDate: task.dueDate ?? defaultDate,
                    category: task.category
                )
            }
            isProcessing = false
            pendingReviewTasks = withDefaultDates
            isReviewingTasks = true
        }
    }

    private var headerSubtitle: String? {
        if isSettingsMode { return settings.hasCompletedOnboarding ? "Preferences" : "Setup" }
        if !isComposerMode { return nil }
        if isReviewingTasks { return "Confirm Tasks" }
        return editingTask == nil ? "New Task" : "Edit Task"
    }

    private var validReviewedTasks: [TodoTask] {
        pendingReviewTasks.compactMap { task in
            let title = task.title.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !title.isEmpty else { return nil }
            return TodoTask(id: task.id, title: title, dueDate: task.dueDate, category: task.category)
        }
    }

    private func confirmReviewedTasks() {
        let toAdd = validReviewedTasks
        guard !toAdd.isEmpty else { return }
        store.addTasks(toAdd)
        closeComposer()
    }

    private func inferQuickDueDate(from text: String) -> Date? {
        let lower = text.lowercased()
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        if lower.contains("today") || lower.contains("hoje") {
            return today
        }
        if lower.contains("tomorrow") || lower.contains("amanhã") || lower.contains("amanha") {
            return calendar.date(byAdding: .day, value: 1, to: today)
        }
        return nil
    }

    private func closeComposer() {
        speechService.stopRecording()
        isProcessing = false
        isComposerMode = false
        isReviewingTasks = false
        pendingReviewTasks = []
        usedDictationInComposer = false
        editingTask = nil
        draftText = ""
        dictationBaseText = ""
    }

    private func formatTimer(_ elapsed: Int, max: Int) -> String {
        String(format: "%02d:%02d / %02d:%02d", elapsed / 60, elapsed % 60, max / 60, max % 60)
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

/// Blue horizontal insertion indicator with a left dot for drag-to-reorder.
struct DropInsertionLine: View {
    var body: some View {
        HStack(spacing: 0) {
            Circle()
                .fill(Color.accentColor)
                .frame(width: 7, height: 7)
            Rectangle()
                .fill(Color.accentColor)
                .frame(height: 2)
        }
        .allowsHitTesting(false)
    }
}

/// Icon button with a reliable hover tooltip inside NSPopover.
struct ActionIconButton: View {
    let systemName: String
    let tint: Color
    let tooltip: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 13))
                .foregroundStyle(tint)
                .frame(width: 24, height: 24)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovering in
            isHovering = hovering
        }
        .overlay(alignment: .top) {
            if isHovering {
                Text(tooltip)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.primary)
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .fill(Color(nsColor: .controlBackgroundColor))
                            .shadow(color: .black.opacity(0.35), radius: 4, y: 2)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 5, style: .continuous)
                            .strokeBorder(Color.primary.opacity(0.15), lineWidth: 0.5)
                    )
                    .offset(y: -26)
                    .allowsHitTesting(false)
                    .zIndex(100)
            }
        }
    }
}
