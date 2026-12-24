import AppKit
import AVFoundation
import Observation
import Speech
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
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleAppResignActive),
            name: NSApplication.didResignActiveNotification,
            object: nil
        )

        let hotkeys = GlobalHotkeyService { [weak self] action in
            guard let self else { return }
            switch action {
            case .voiceCapture:
                self.openPopover(mode: .newVoice)
            case .textCapture:
                self.openPopover(mode: .newText)
            case .openList:
                self.openPopover(mode: .list)
            }
        }
        hotkeys.register(voice: settings.voiceShortcut, text: settings.textShortcut, list: settings.listShortcut)
        self.hotkeyService = hotkeys

        if !settings.hasCompletedOnboarding {
            Self.requestInitialPermissions()
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) { [weak self] in
                self?.openPopover(mode: .preferences)
            }
        }

        // Pré-aquece a LLM local e os efeitos sonoros para evitar delay na primeira ação
        parserService.prewarm(localeIdentifier: settings.effectiveLocaleIdentifier)
        SoundEffectService.preload()
    }

    private nonisolated static func requestInitialPermissions() {
        AVCaptureDevice.requestAccess(for: .audio) { _ in }
        SFSpeechRecognizer.requestAuthorization { _ in }
    }

    private func setupStatusBarAndPopover() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = item.button {
            button.imagePosition = .imageOnly
            button.action = #selector(togglePopover(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }
        self.statusItem = item
        updateStatusBarBadge()

        let contentView = MenuBarContentView(
            store: store,
            speechService: speechService,
            parserService: parserService,
            settings: settings,
            coordinator: coordinator,
            onClosePopover: { [weak self] in
                self?.popover?.performClose(nil)
            },
            onShortcutsChanged: { [weak self] in
                guard let self else { return }
                self.hotkeyService?.register(
                    voice: self.settings.voiceShortcut,
                    text: self.settings.textShortcut,
                    list: self.settings.listShortcut
                )
            }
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
        button.title = ""
        button.image = makeMenuBarTemplateImage(pendingCount: count)
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        guard let popover else { return }
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            showStatusBarContextMenu()
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            openPopover(mode: .list)
        }
    }

    private func showStatusBarContextMenu() {
        guard let statusItem else { return }
        let menu = NSMenu()

        let settingsItem = NSMenuItem(title: "Settings...", action: #selector(menuOpenSettings), keyEquivalent: ",")
        settingsItem.target = self
        menu.addItem(settingsItem)

        menu.addItem(.separator())

        let archivedItem = NSMenuItem(title: "Archived Tasks (\(store.archivedTasks.count))", action: #selector(menuOpenArchived), keyEquivalent: "")
        archivedItem.target = self
        menu.addItem(archivedItem)

        let clearDoneItem = NSMenuItem(title: "Clear Done", action: #selector(menuClearDone), keyEquivalent: "")
        clearDoneItem.target = self
        clearDoneItem.isEnabled = !store.doneTasks.isEmpty
        menu.addItem(clearDoneItem)

        menu.addItem(.separator())

        if UpdateChecker.shared.updateAvailable, let latest = UpdateChecker.shared.latestVersion {
            let updateItem = NSMenuItem(title: "Update Available (v\(latest))…", action: #selector(menuCheckForUpdates), keyEquivalent: "")
            updateItem.target = self
            menu.addItem(updateItem)
        } else {
            let checkItem = NSMenuItem(title: "Check for Updates…", action: #selector(menuCheckForUpdates), keyEquivalent: "")
            checkItem.target = self
            menu.addItem(checkItem)
        }

        let aboutItem = NSMenuItem(title: "About VoiceTodoer", action: #selector(menuOpenAbout), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "Quit VoiceTodoer", action: #selector(menuQuit), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        statusItem.menu = menu
        statusItem.button?.performClick(nil)
        statusItem.menu = nil
    }

    @objc private func menuOpenSettings() {
        openPopover(mode: .preferences)
    }

    @objc private func menuOpenArchived() {
        openPopover(mode: .list)
    }

    @objc private func menuClearDone() {
        store.clearDone()
    }

    @objc private func menuCheckForUpdates() {
        if UpdateChecker.shared.updateAvailable, let latest = UpdateChecker.shared.latestVersion {
            UpdateChecker.shared.promptToDownload(version: latest)
        } else {
            Task { await UpdateChecker.shared.checkForUpdates(manual: true) }
        }
    }

    @objc private func menuOpenAbout() {
        openPopover(mode: .preferences)
    }

    @objc private func menuQuit() {
        NSApp.terminate(nil)
    }

    func openPopover(mode: PopoverCoordinator.LaunchMode) {
        guard let popover, let button = statusItem?.button else { return }

        store.pruneExpiredDoneTasks(olderThanDays: settings.doneRetentionDays)

        if mode == .newVoice {
            parserService.prewarm(localeIdentifier: settings.effectiveLocaleIdentifier)
        }

        coordinator.request(mode)

        NSApp.activate(ignoringOtherApps: true)
        if !popover.isShown {
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        }
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func handleAppResignActive() {
        popover?.performClose(nil)
    }

    func popoverDidClose(_ notification: Notification) {
        speechService.stopRecording()
    }

    private func makeMenuBarTemplateImage(pendingCount: Int) -> NSImage {
        let countText = pendingCount > 0 ? "\(pendingCount)" : ""
        let font = NSFont.monospacedDigitSystemFont(ofSize: 11.5, weight: .semibold)
        let attrs: [NSAttributedString.Key: Any] = [
            .font: font,
            .foregroundColor: NSColor.labelColor
        ]
        let textSize = countText.isEmpty ? .zero : (countText as NSString).size(withAttributes: attrs)

        let height: CGFloat = 18
        let width: CGFloat = pendingCount > 0 ? (22 + textSize.width + 6) : 18
        let size = NSSize(width: ceil(width), height: height)

        let image = NSImage(size: size, flipped: false) { _ in
            NSColor.labelColor.setStroke()
            NSColor.labelColor.setFill()

            if pendingCount > 0 {
                // Outer pill border: (icone X)
                let pillRect = NSRect(x: 0.75, y: 0.75, width: size.width - 1.5, height: height - 1.5)
                let pillPath = NSBezierPath(roundedRect: pillRect, xRadius: (height - 1.5) / 2, yRadius: (height - 1.5) / 2)
                pillPath.lineWidth = 1.25
                pillPath.stroke()
            }

            // S3 3-bar voice symbol (without inner circle border)
            let iconOffsetX: CGFloat = pendingCount > 0 ? 5.0 : 2.5
            let bars: [(dx: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat)] = [
                (0.0, 6.5, 2.0, 5.0),
                (3.6, 4.2, 2.0, 9.6),
                (7.2, 5.5, 2.0, 7.0)
            ]
            for bar in bars {
                let path = NSBezierPath(
                    roundedRect: NSRect(x: iconOffsetX + bar.dx, y: bar.y, width: bar.w, height: bar.h),
                    xRadius: bar.w / 2,
                    yRadius: bar.w / 2
                )
                path.fill()
            }

            if pendingCount > 0 {
                let textX = iconOffsetX + 9.2 + 5.0
                let textY = (height - textSize.height) / 2.0
                (countText as NSString).draw(at: NSPoint(x: textX, y: textY), withAttributes: attrs)
            }

            return true
        }
        image.isTemplate = true
        return image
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
