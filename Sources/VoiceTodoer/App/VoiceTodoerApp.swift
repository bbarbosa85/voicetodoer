import AppKit
import SwiftUI

@main
struct VoiceTodoerApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuBarContentView(
                store: appDelegate.store,
                onVoiceCapture: { appDelegate.openCapture(mode: .voice) },
                onTextCapture: { appDelegate.openCapture(mode: .text) }
            )
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "checklist")
                let count = appDelegate.store.pendingTasks.count
                if count > 0 {
                    Text("\(count)")
                }
            }
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let store = TaskStore()
    let speechService = SpeechCaptureService()
    let parserService = LocalTaskParserService()
    let panelController = QuickCapturePanelController()
    private var hotkeyService: GlobalHotkeyService?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Mantém o app apenas na Menu Bar (sem ícone no Dock)
        NSApp.setActivationPolicy(.accessory)

        let hotkeys = GlobalHotkeyService { [weak self] action in
            guard let self else { return }
            switch action {
            case .voiceCapture:
                self.openCapture(mode: .voice)
            case .textCapture:
                self.openCapture(mode: .text)
            }
        }
        hotkeys.registerDefaults()
        self.hotkeyService = hotkeys
    }

    func openCapture(mode: QuickCapturePanelController.Mode) {
        panelController.show(mode: mode, speechService: speechService) { [weak self] rawText in
            guard let self else { return }
            let parsed = await self.parserService.parseTasks(from: rawText)
            self.store.addTasks(parsed)
        }
    }
}
