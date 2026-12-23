import AppKit
import Observation
import SwiftUI

/// Coordena o estado de abertura do compositor dentro do único balão da Menu Bar.
@MainActor
@Observable
final class PopoverCoordinator {
    enum LaunchMode {
        case list
        case newText
        case newVoice
        case preferences
    }

    var pendingLaunchMode: LaunchMode?
    var launchToken: UUID = UUID()

    func request(_ mode: LaunchMode) {
        pendingLaunchMode = mode
        launchToken = UUID()
    }
}

@main
struct VoiceTodoerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        // Sem janelas extras: toda a UI principal vive no NSPopover da Menu Bar
        Settings {
            EmptyView()
        }
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    let settings = AppSettings()
    let store = TaskStore()
    let speechService = SpeechCaptureService()
    let parserService = LocalTaskParserService()
    let coordinator = PopoverCoordinator()

    private var statusItem: NSStatusItem?
    private var popover: NSPopover?
    private var hotkeyService: GlobalHotkeyService?
    private var escapeMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Mantém o app apenas na Menu Bar (sem ícone no Dock)
        NSApp.setActivationPolicy(.accessory)

        store.pruneExpiredDoneTasks(olderThanDays: settings.doneRetentionDays)

        setupStatusBarAndPopover()
        observePendingCount()
        installEscapeMonitor()

        let hotkeys = GlobalHotkeyService { [weak self] action in
            guard let self else { return }
            switch action {
            case .voiceCapture:
                self.openPopover(mode: .newVoice)
            case .textCapture:
                self.openPopover(mode: .newText)
            }
        }
        hotkeys.registerDefaults()
        self.hotkeyService = hotkeys

        if !settings.hasCompletedOnboarding {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.openPopover(mode: .preferences)
            }
        }

        // Pré-aquece a LLM local para reduzir a latência no primeiro ditado
        parserService.prewarm(localeIdentifier: settings.selectedLocaleIdentifier)
    }

    private func setupStatusBarAndPopover() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.image = NSImage(systemSymbolName: "checklist", accessibilityDescription: "VoiceTodoer")
            button.imagePosition = .imageLeading
            button.action = #selector(togglePopover(_:))
            button.target = self
        }
        self.statusItem = item
        updateStatusBarBadge()

        let contentView = MenuBarContentView(
            store: store,
            speechService: speechService,
            parserService: parserService,
            settings: settings,
            coordinator: coordinator
        )

        let hostingController = NSHostingController(rootView: contentView)
        hostingController.sizingOptions = [.preferredContentSize]

        let popover = NSPopover()
        popover.contentViewController = hostingController
        popover.behavior = .transient
        popover.animates = true
        popover.delegate = self
        self.popover = popover
    }

    private func observePendingCount() {
        withObservationTracking {
            _ = store.activeTasks.count
        } onChange: { [weak self] in
            Task { @MainActor [weak self] in
                self?.updateStatusBarBadge()
                self?.observePendingCount()
            }
        }
    }

    private func updateStatusBarBadge() {
        guard let button = statusItem?.button else { return }
        let count = store.activeTasks.count
        button.title = count > 0 ? " \(count)" : ""
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let popover else { return }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            openPopover(mode: .list)
        }
    }

    func openPopover(mode: PopoverCoordinator.LaunchMode) {
        guard let popover, let button = statusItem?.button else { return }

        store.pruneExpiredDoneTasks(olderThanDays: settings.doneRetentionDays)

        if mode == .newVoice {
            parserService.prewarm(localeIdentifier: settings.selectedLocaleIdentifier)
        }

        coordinator.request(mode)

        NSApp.activate(ignoringOtherApps: true)
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKey()
    }

    func popoverDidClose(_ notification: Notification) {
        speechService.stopRecording()
    }

    private func installEscapeMonitor() {
        escapeMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self,
                  event.keyCode == 53, // Escape
                  self.popover?.isShown == true,
                  self.speechService.isRecording else {
                return event
            }
            self.speechService.stopRecording()
            return nil // Consome o Esc para não fechar o NSPopover durante o ditado
        }
    }
}
