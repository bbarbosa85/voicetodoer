import AppKit
import SwiftUI

/// Pop-up flutuante (estilo pílula/Spotlight) para captura rápida por voz (⌥Z) ou texto (⌥X).
@MainActor
final class QuickCapturePanelController {
    enum Mode {
        case voice
        case text
    }

    private var panel: NSPanel?

    func show(
        mode: Mode,
        speechService: SpeechCaptureService,
        onSubmit: @escaping @MainActor (String) async -> Void
    ) {
        close()

        let view = QuickCaptureView(
            mode: mode,
            speechService: speechService,
            onCancel: { [weak self] in
                speechService.stopRecording()
                self?.close()
            },
            onSubmit: { [weak self] text in
                speechService.stopRecording()
                self?.close()
                await onSubmit(text)
            }
        )

        let hosting = NSHostingView(rootView: view)
        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 150),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.titleVisibility = .hidden
        panel.titlebarAppearsTransparent = true
        panel.isFloatingPanel = true
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.isMovableByWindowBackground = true
        panel.contentView = hosting
        panel.center()
        panel.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
        self.panel = panel

        if mode == .voice {
            Task {
                await speechService.startRecording()
            }
        }
    }

    func close() {
        panel?.close()
        panel = nil
    }
}

private struct QuickCaptureView: View {
    let mode: QuickCapturePanelController.Mode
    @Bindable var speechService: SpeechCaptureService
    let onCancel: () -> Void
    let onSubmit: (String) async -> Void

    @State private var manualText: String = ""
    @State private var isProcessing = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Image(systemName: mode == .voice ? "mic.fill" : "keyboard")
                    .foregroundStyle(mode == .voice ? .red : .accentColor)
                Text(mode == .voice ? "Ditando tarefas (100% local)..." : "Nova tarefa rápida")
                    .font(.headline)
                Spacer()
                Button("Esc", action: onCancel)
                    .buttonStyle(.borderless)
                    .foregroundStyle(.secondary)
            }

            if mode == .voice {
                Text(speechService.transcript.isEmpty ? "Fale naturalmente suas tarefas..." : speechService.transcript)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .foregroundStyle(speechService.transcript.isEmpty ? .secondary : .primary)
                    .lineLimit(3)
                if let error = speechService.errorMessage {
                    Text(error)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            } else {
                TextField("Ex: ligar pro dentista amanhã e pagar conta de luz", text: $manualText)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        submitCurrentText()
                    }
            }

            HStack {
                Spacer()
                Button("Cancelar", action: onCancel)
                Button(isProcessing ? "Processando..." : "Criar Tarefas") {
                    submitCurrentText()
                }
                .buttonStyle(.borderedProminent)
                .disabled(isProcessing || currentText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 460)
    }

    private var currentText: String {
        mode == .voice ? speechService.transcript : manualText
    }

    private func submitCurrentText() {
        let text = currentText
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        isProcessing = true
        Task {
            await onSubmit(text)
        }
    }
}
