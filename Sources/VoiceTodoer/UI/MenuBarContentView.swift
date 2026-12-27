import AppKit
import SwiftUI

/// Sidebar tabs for the Menu Bar popover.
enum TaskTab: String, CaseIterable, Identifiable {
    case todo = "To Do"
    case doing = "Doing"
    case done = "Done"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .todo: return "tray.full"
        case .doing: return "bolt.fill"
        case .done: return "checkmark.circle"
        }
    }

    var tintColor: Color {
        switch self {
        case .todo: return .blue
        case .doing: return .orange
        case .done: return .green
        }
    }
}

enum WorkspaceDisplayMode: String, CaseIterable, Identifiable {
    case list = "List"
    case kanban = "Kanban"
    case calendar = "Calendar"

    var id: String { rawValue }

    var icon: String {
        switch self {
        case .list: return "list.bullet"
        case .kanban: return "rectangle.split.3x1"
        case .calendar: return "calendar"
        }
    }
}

/// Main content displayed when clicking the Menu Bar icon.
struct MenuBarContentView: View {
    @Bindable var store: TaskStore
    @Bindable var speechService: SpeechCaptureService
    let parserService: LocalTaskParserService
    @Bindable var settings: AppSettings
    @Bindable var coordinator: PopoverCoordinator
    let onClosePopover: () -> Void
    let onShortcutsChanged: () -> Void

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
    @State private var showScheduledInToDo = true
    @State private var hoveredTab: TaskTab?
    @State private var hoveredTaskID: UUID?
    @State private var selectedTaskID: UUID?
    @State private var keyMonitor: Any?
    @State private var draggingTaskID: UUID?
    @State private var dropTargetTaskID: UUID?
    @State private var inlineEditingTaskID: UUID?
    @State private var inlineEditingTitle: String = ""
    @FocusState private var isInlineEditFocused: Bool
    @State private var scheduledDisplayMode: ScheduledDisplayMode = .calendar
    @State private var selectedCalendarDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var isSettingsMode = false
    @State private var isAboutMode = false
    @State private var isArchivedMode = false
    @State private var isComposerMode = false
    @State private var isSearchVisible = false
    @State private var searchText = ""
    @FocusState private var isSearchFocused: Bool
    @State private var schedulingTask: TodoTask?
    @State private var contextScheduleDate: Date = Calendar.current.startOfDay(for: Date())
    @State private var noteEditingTask: TodoTask?
    @State private var draftNoteText: String = ""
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
                HStack(spacing: 7) {
                    VoiceTodoerLogoView(size: 18)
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
                if !isComposerMode && !isSettingsMode && !isAboutMode && !isArchivedMode {
                    workspacePillBar
                    Spacer()
                }
                if isSettingsMode || isAboutMode || isArchivedMode {
                    if isAboutMode || isArchivedMode || settings.hasCompletedOnboarding {
                        Button {
                            isSettingsMode = false
                            isAboutMode = false
                            isArchivedMode = false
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
                    HStack(spacing: 4) {
                        if isSearchVisible {
                            HStack(spacing: 5) {
                                TextField("Search...", text: $searchText)
                                    .textFieldStyle(.plain)
                                    .font(.system(size: 12))
                                    .frame(width: 120)
                                    .focused($isSearchFocused)
                                if !searchText.isEmpty {
                                    Button {
                                        searchText = ""
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    .buttonStyle(.plain)
                                }
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(
                                Capsule()
                                    .fill(Color.primary.opacity(0.08))
                            )
                            .overlay(
                                Capsule()
                                    .strokeBorder(Color.primary.opacity(0.14), lineWidth: 1)
                            )
                        }

                        Button {
                            isSearchVisible.toggle()
                            if isSearchVisible {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
                                    isSearchFocused = true
                                }
                            } else {
                                searchText = ""
                            }
                        } label: {
                            Image(systemName: isSearchVisible ? "xmark" : "magnifyingglass")
                                .font(.system(size: 12.5))
                                .foregroundStyle(isSearchVisible ? Color.accentColor : .secondary)
                                .frame(width: 22, height: 22)
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut("f", modifiers: .command)
                        .help(isSearchVisible ? "Close Search" : "Search (⌘F)")
                    }

                    Menu {
                        Button("Settings...") {
                            closeComposer()
                            isSettingsMode = true
                        }
                        .keyboardShortcut(",", modifiers: .command)
                        Divider()
                        Button("Archived Tasks (\(store.archivedTasks.count))") {
                            closeComposer()
                            isArchivedMode = true
                        }
                        Divider()
                        if UpdateChecker.shared.updateAvailable, let latest = UpdateChecker.shared.latestVersion {
                            Button("Update Available (v\(latest))…") {
                                UpdateChecker.shared.promptToDownload(version: latest)
                            }
                        } else {
                            Button("Check for Updates…") {
                                Task { await UpdateChecker.shared.checkForUpdates(manual: true) }
                            }
                        }
                        Button("About VoiceTodoer") {
                            closeComposer()
                            isAboutMode = true
                        }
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

            if isArchivedMode {
                ArchivedContentView(store: store)
            } else if isAboutMode {
                AboutContentView()
            } else if isSettingsMode {
                PreferencesContentView(
                    settings: settings,
                    isFirstRun: !settings.hasCompletedOnboarding,
                    onClose: {
                        isSettingsMode = false
                    },
                    onRetentionChanged: {
                        store.pruneExpiredDoneTasks(olderThanDays: settings.doneRetentionDays)
                    },
                    onShortcutsChanged: onShortcutsChanged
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
                    KanbanBoardView(store: store, showScheduled: $showScheduledInToDo, searchText: searchText) { task in
                        startEditing(task)
                    }
                } else if workspaceMode == .calendar {
                    // Calendar mode: full-width monthly calendar + selected day tasks
                    calendarWorkspaceView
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

                // Footer: Close button on bottom-left, centered shortcuts, action buttons on bottom-right
                HStack(spacing: 8) {
                    Button("Close", action: onClosePopover)
                        .buttonStyle(.bordered)
                        .controlSize(.small)

                    Spacer()

                    Text("Shortcuts: \(settings.voiceShortcut.displayString) Voice · \(settings.textShortcut.displayString) Text · \(settings.listShortcut.displayString) List")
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
                        Label("Dictate (\(settings.voiceShortcut.displayString))", systemImage: "mic.fill")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.small)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
            }
        }
        .frame(width: (!isComposerMode && !isSettingsMode && !isAboutMode && !isArchivedMode) ? 700 : 520)
        .onAppear {
            UpdateChecker.shared.checkOnLaunchIfNeeded()
            installKeyMonitor()
            if selectedTaskID == nil {
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
            }
        }
        .onDisappear {
            removeKeyMonitor()
        }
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
        .popover(item: $noteEditingTask, arrowEdge: .trailing) { task in
            VStack(alignment: .leading, spacing: 8) {
                Text("Task Note")
                    .font(.caption.bold())
                TextField("Add a short note...", text: $draftNoteText, axis: .vertical)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 12))
                    .lineLimit(2...4)
                    .frame(width: 240)
                HStack {
                    Button("Cancel") {
                        noteEditingTask = nil
                    }
                    .controlSize(.small)
                    Spacer()
                    Button("Save") {
                        store.setNotes(draftNoteText, for: task.id)
                        noteEditingTask = nil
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
                    HStack(spacing: 6) {
                        Image(systemName: mode.icon)
                            .font(.system(size: 12.5, weight: .medium))
                        Text(mode.rawValue)
                            .font(.system(size: 12.5, weight: isSelected ? .semibold : .medium))
                    }
                    .foregroundStyle(isSelected ? .primary : .secondary)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 6)
                    .background(
                        Capsule()
                            .fill(isSelected ? Color.primary.opacity(0.16) : Color.clear)
                    )
                    .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        }
        .padding(4)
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
            if selectedTab == .todo {
                HStack(spacing: 6) {
                    Spacer()
                    Toggle("Show Scheduled", isOn: $showScheduledInToDo)
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.bottom, 4)
                todoGroupedList
            } else {
                if selectedTab == .done && !store.doneTasks.isEmpty {
                    HStack {
                        Spacer()
                        Button("Clear Done") {
                            store.clearDone()
                        }
                        .controlSize(.small)
                        .font(.caption)
                    }
                    .padding(.trailing, 4)
                }
                let displayed = tasks(for: selectedTab)
                if displayed.isEmpty {
                    VStack(spacing: 10) {
                        Text(emptyMessage(for: selectedTab))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                        if selectedTab == .doing {
                            Button("Go to To Do") {
                                selectedTab = .todo
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.small)
                        }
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

    private var calendarWorkspaceView: some View {
        HStack(alignment: .top, spacing: 14) {
            ScheduledCalendarView(
                scheduledTasks: store.scheduledTasks,
                selectedDate: $selectedCalendarDate
            )
            .frame(width: 260)

            Divider()

            VStack(alignment: .leading, spacing: 8) {
                Text(formatDueDate(selectedCalendarDate))
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(Calendar.current.isDateInToday(selectedCalendarDate) ? .blue : .secondary)

                let dayTasks = scheduledTasks(on: selectedCalendarDate)
                if dayTasks.isEmpty {
                    VStack {
                        Text("No tasks scheduled for \(formatDueDate(selectedCalendarDate)).")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 190)
                } else if dayTasks.count <= 5 {
                    taskRows(dayTasks)
                        .frame(minHeight: 190, alignment: .top)
                } else {
                    ScrollView {
                        taskRows(dayTasks)
                    }
                    .frame(height: 230)
                }
            }
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .padding(14)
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
                        if inlineEditingTaskID == task.id {
                            TextField("Task title...", text: $inlineEditingTitle)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(size: 13))
                                .focused($isInlineEditFocused)
                                .onSubmit {
                                    commitInlineEdit(for: task)
                                }
                                .onExitCommand {
                                    inlineEditingTaskID = nil
                                }
                        } else {
                            Text(task.title)
                                .font(.system(size: 13))
                                .strikethrough(task.isCompleted)
                                .foregroundStyle(task.isCompleted ? .secondary : .primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let notes = task.notes, !notes.isEmpty {
                            Text(notes)
                                .font(.caption2)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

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

                    Menu {
                        TaskMenuItems(
                            task: task,
                            store: store,
                            onEdit: { startEditing(task) },
                            onEditNote: {
                                draftNoteText = task.notes ?? ""
                                noteEditingTask = task
                            },
                            onScheduleCustomDate: {
                                contextScheduleDate = task.dueDate ?? Calendar.current.startOfDay(for: Date())
                                schedulingTask = task
                            }
                        )
                    } label: {
                        Image(systemName: "slider.horizontal.3")
                            .font(.system(size: 13))
                            .foregroundStyle(.secondary)
                            .frame(width: 24, height: 24)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                    .help("More actions")
                }
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(
                            selectedTaskID == task.id
                            ? Color.accentColor.opacity(0.12)
                            : (hoveredTaskID == task.id ? Color.primary.opacity(0.06) : Color.clear)
                        )
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .strokeBorder(
                            selectedTaskID == task.id
                            ? Color.accentColor.opacity(0.45)
                            : (hoveredTaskID == task.id ? Color.primary.opacity(0.14) : Color.clear),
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
                    Button {
                        startEditing(task)
                    } label: {
                        Label("Edit Task", systemImage: "pencil")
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

    // MARK: - To Do Grouped List (Today, Tomorrow, Full Date, No Date)

    @ViewBuilder
    private var todoGroupedList: some View {
        let grouped = groupedToDoTasks()
        if grouped.isEmpty {
            VStack(spacing: 6) {
                Text(!showScheduledInToDo ? "No tasks for today." : emptyMessage(for: .todo))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
            .frame(maxWidth: .infinity, minHeight: 190)
            .padding(.horizontal, 12)
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(grouped, id: \.key) { section in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(section.title)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(section.isOverdue ? .red : (section.isToday ? .blue : .secondary))
                                .padding(.top, 2)

                            taskRows(section.tasks)
                        }
                    }
                }
            }
            .frame(minHeight: 180, maxHeight: 260)
        }
    }

    private func groupedToDoTasks() -> [(key: String, title: String, isToday: Bool, isOverdue: Bool, tasks: [TodoTask])] {
        let calendar = Calendar.current
        let startOfToday = calendar.startOfDay(for: Date())
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        let baseToDo = query.isEmpty
            ? store.todoTasks
            : store.todoTasks.filter {
                $0.title.localizedCaseInsensitiveContains(query)
                || ($0.notes?.localizedCaseInsensitiveContains(query) ?? false)
            }
        let source = showScheduledInToDo
            ? baseToDo
            : baseToDo.filter { task in
                guard let due = task.dueDate else { return true }
                return calendar.isDateInToday(due)
            }

        let overdue = source.filter { ($0.dueDate ?? .distantFuture) < startOfToday }
        let dated = source.filter {
            guard let due = $0.dueDate else { return false }
            return due >= startOfToday
        }
        let undated = source.filter { $0.dueDate == nil }

        var sections: [(key: String, title: String, isToday: Bool, isOverdue: Bool, tasks: [TodoTask])] = []

        if !overdue.isEmpty {
            sections.append((key: "overdue", title: "Overdue", isToday: false, isOverdue: true, tasks: overdue))
        }

        let dict = Dictionary(grouping: dated) { task in
            calendar.startOfDay(for: task.dueDate ?? Date())
        }

        let datedSections: [(key: String, title: String, isToday: Bool, isOverdue: Bool, tasks: [TodoTask])] = dict.keys.sorted().map { date in
            let title: String
            let isToday = calendar.isDateInToday(date)
            if isToday {
                title = "Today"
            } else if calendar.isDateInTomorrow(date) {
                title = "Tomorrow"
            } else {
                title = date.formatted(.dateTime.month(.wide).day().year())
            }
            return (key: "\(date.timeIntervalSince1970)", title: title, isToday: isToday, isOverdue: false, tasks: dict[date] ?? [])
        }
        sections.append(contentsOf: datedSections)

        if !undated.isEmpty {
            sections.append((key: "no-date", title: "No Date", isToday: false, isOverdue: false, tasks: undated))
        }
        return sections
    }

    // MARK: - Helpers

    private func tasks(for tab: TaskTab) -> [TodoTask] {
        let base: [TodoTask]
        switch tab {
        case .todo: base = store.todoTasks
        case .doing: base = store.doingTasks
        case .done: base = store.doneTasks
        }
        let query = searchText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return base }
        return base.filter {
            $0.title.localizedCaseInsensitiveContains(query)
            || ($0.notes?.localizedCaseInsensitiveContains(query) ?? false)
        }
    }

    private func emptyMessage(for tab: TaskTab) -> String {
        switch tab {
        case .todo: return "No tasks to do.\nClick + New or press ⌥Z."
        case .doing: return "Nothing in progress right now."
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
            selectedTaskID = currentVisibleTasksForKeyboard().first?.id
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
            parserService.prewarm(localeIdentifier: settings.effectiveLocaleIdentifier)
            Task {
                await speechService.startRecording(localeIdentifier: settings.effectiveLocaleIdentifier)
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
        inlineEditingTaskID = task.id
        inlineEditingTitle = task.title
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            isInlineEditFocused = true
        }
    }

    private func commitInlineEdit(for task: TodoTask) {
        let trimmed = inlineEditingTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            store.updateTask(task, title: trimmed, dueDate: task.dueDate, category: task.category)
        }
        inlineEditingTaskID = nil
    }

    private func toggleDictation() {
        if speechService.isRecording {
            speechService.stopRecording()
        } else {
            dictationBaseText = draftText.trimmingCharacters(in: .whitespacesAndNewlines)
            usedDictationInComposer = true
            Task {
                await speechService.startRecording(localeIdentifier: settings.effectiveLocaleIdentifier)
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
        let locale = settings.effectiveLocaleIdentifier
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
        if isArchivedMode { return "Archived" }
        if isAboutMode { return "About" }
        if isSettingsMode { return settings.hasCompletedOnboarding ? "Preferences" : "Setup" }
        if !isComposerMode { return nil }
        if isReviewingTasks { return "Confirm Tasks" }
        return editingTask == nil ? "New Task" : "Edit Task"
    }

    private var aboutContentView: some View {
        VStack(spacing: 14) {
            VoiceTodoerLogoView(size: 72)

            VStack(spacing: 4) {
                Text("VoiceTodoer")
                    .font(.title3.bold())
                Text("Version \(Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.1.0")")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("100% local & offline voice-to-task menu bar app for macOS.\nPowered by on-device Speech & Apple Intelligence.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 24)

            HStack(spacing: 12) {
                if let githubURL = URL(string: "https://github.com/bbarbosa85/mac-voice-todoer") {
                    Link("GitHub", destination: githubURL)
                        .font(.caption.weight(.medium))
                }
                Text("·").foregroundStyle(.tertiary)
                if let siteURL = URL(string: "https://bbarbosa85.github.io/mac-voice-todoer/") {
                    Link("Website", destination: siteURL)
                        .font(.caption.weight(.medium))
                }
            }
        }
        .padding(.vertical, 28)
        .frame(maxWidth: .infinity)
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

    private func currentVisibleTasksForKeyboard() -> [TodoTask] {
        switch workspaceMode {
        case .list:
            switch selectedTab {
            case .todo:
                return store.todoTasks.filter { showScheduledInToDo || $0.dueDate == nil || Calendar.current.isDateInToday($0.dueDate!) }
            case .doing:
                return store.doingTasks
            case .done:
                return store.doneTasks
            }
        case .kanban:
            return store.todoTasks + store.doingTasks + store.doneTasks
        case .calendar:
            return store.tasks.filter { task in
                guard let due = task.dueDate else { return false }
                return Calendar.current.isDate(due, inSameDayAs: selectedCalendarDate)
            }
        }
    }

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            handleKeyDown(event)
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor {
            NSEvent.removeMonitor(keyMonitor)
            self.keyMonitor = nil
        }
    }

    private func handleKeyDown(_ event: NSEvent) -> NSEvent? {
        guard !isComposerMode && !isSettingsMode && !isAboutMode && !isArchivedMode else { return event }
        guard inlineEditingTaskID == nil else { return event }
        if NSApp.keyWindow?.firstResponder is NSTextView { return event }

        if event.modifierFlags.contains(.command) {
            switch event.keyCode {
            case 18: // Cmd+1 -> List
                workspaceMode = .list
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            case 19: // Cmd+2 -> Kanban
                workspaceMode = .kanban
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            case 20: // Cmd+3 -> Calendar
                workspaceMode = .calendar
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            case 43: // Cmd+, -> Settings
                closeComposer()
                isAboutMode = false
                isArchivedMode = false
                isSettingsMode = true
                return nil
            default:
                break
            }
        }

        if workspaceMode == .list && !event.modifierFlags.contains(.option) && !event.modifierFlags.contains(.command) {
            switch event.keyCode {
            case 18: // 1 -> To Do
                selectedTab = .todo
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            case 19: // 2 -> Doing
                selectedTab = .doing
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            case 20: // 3 -> Done
                selectedTab = .done
                selectedTaskID = currentVisibleTasksForKeyboard().first?.id
                return nil
            default:
                break
            }
        }

        let tasks = currentVisibleTasksForKeyboard()
        guard !tasks.isEmpty else { return event }

        let currentIndex = selectedTaskID.flatMap { id in tasks.firstIndex(where: { $0.id == id }) } ?? 0
        let currentTask = tasks[currentIndex]

        switch event.keyCode {
        case 126: // Up arrow
            let prev = max(0, currentIndex - 1)
            selectedTaskID = tasks[prev].id
            return nil
        case 125: // Down arrow
            let next = min(tasks.count - 1, currentIndex + 1)
            selectedTaskID = tasks[next].id
            return nil
        case 49: // Space -> toggle Done
            store.toggle(currentTask)
            return nil
        case 36: // Return -> inline edit
            startEditing(currentTask)
            return nil
        case 123 where event.modifierFlags.contains(.option): // Option + Left
            switch currentTask.status {
            case .done: store.setStatus(.doing, for: currentTask.id)
            case .doing: store.setStatus(.todo, for: currentTask.id)
            case .todo: break
            }
            return nil
        case 124 where event.modifierFlags.contains(.option): // Option + Right
            switch currentTask.status {
            case .todo: store.setStatus(.doing, for: currentTask.id)
            case .doing: store.setStatus(.done, for: currentTask.id)
            case .done: break
            }
            return nil
        default:
            return event
        }
    }
}

