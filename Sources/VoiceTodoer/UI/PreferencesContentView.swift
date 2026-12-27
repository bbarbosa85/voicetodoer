import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Inline Preferences & Initial Setup view rendered directly inside the Menu Bar popover.
struct PreferencesContentView: View {
    @Bindable var settings: AppSettings
    let isFirstRun: Bool
    let onClose: () -> Void
    let onRetentionChanged: () -> Void
    let onShortcutsChanged: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if isFirstRun {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Welcome to VoiceTodoer")
                        .font(.headline)
                    Text("Everything runs 100% locally on your Mac — no account, no cloud.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            // Card 1: Dictation Language & System Permissions / Diagnostics
            settingsCard {
                HStack {
                    Text("Dictation Language")
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker("", selection: $settings.selectedLocaleIdentifier) {
                        Text("System Default").tag("system")
                        Divider()
                        ForEach(DictationLanguageOption.systemSupported) { option in
                            Text(option.displayName).tag(option.id)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 185, alignment: .trailing)
                }

                Divider()

                diagnosticRow(
                    title: "Microphone Access",
                    isReady: settings.isMicrophoneReady,
                    readyLabel: "Ready",
                    pendingLabel: "Setup needed",
                    accent: .orange,
                    helpText: "Allow VoiceTodoer to access your microphone in System Settings → Privacy & Security → Microphone.",
                    actionTitle: "Microphone Settings",
                    settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_Microphone"
                )

                diagnosticRow(
                    title: "Speech Recognition Permission",
                    isReady: settings.isSpeechPermissionReady,
                    readyLabel: "Ready",
                    pendingLabel: "Setup needed",
                    accent: .orange,
                    helpText: "Allow VoiceTodoer to use Speech Recognition in System Settings → Privacy & Security → Speech Recognition.",
                    actionTitle: "Speech Settings",
                    settingsURL: "x-apple.systempreferences:com.apple.preference.security?Privacy_SpeechRecognition"
                )

                diagnosticRow(
                    title: "Offline Dictation (\(settings.selectedLanguageName))",
                    isReady: settings.isOnDeviceSpeechReady,
                    readyLabel: "Ready",
                    pendingLabel: "Setup needed",
                    accent: .orange,
                    helpText: "Enable Dictation and download this language in System Settings → Keyboard → Dictation → Languages.",
                    actionTitle: "Keyboard Settings",
                    settingsURL: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension"
                )

                diagnosticRow(
                    title: "Mac Local AI (Apple Intelligence)",
                    isReady: settings.isLocalLLMReady,
                    readyLabel: "Active",
                    pendingLabel: "Optional",
                    accent: .blue,
                    helpText: "Enable Apple Intelligence to split dictated phrases into multiple tasks automatically.",
                    actionTitle: "AI Settings",
                    settingsURL: "x-apple.systempreferences:com.apple.Siri-Settings.extension"
                )

                Divider()

                HStack(spacing: 10) {
                    Button("Install New Language…") {
                        if let url = URL(string: "https://voicetodoer.batora.net/docs.html#dictation-languages") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(.link)
                    .font(.system(size: 11.5))
                    Spacer()
                    Button("Keyboard Settings…") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Keyboard-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                    Button("Check Again") {
                        settings.refreshReadiness()
                    }
                    .controlSize(.small)
                }
            }

            // Card 2: Auto-clear Done tasks
            settingsCard {
                HStack {
                    Text("Auto-clear Done tasks")
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker("", selection: $settings.doneRetentionDays) {
                        ForEach(DoneRetentionOption.presets) { option in
                            Text(option.label).tag(option.id)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 185, alignment: .trailing)
                    .onChange(of: settings.doneRetentionDays) { _, _ in
                        onRetentionChanged()
                    }
                }
            }

            // Card 3: Launch at Login
            settingsCard {
                HStack {
                    Text("Launch at Login")
                        .font(.system(size: 12.5))
                    Spacer()
                    Toggle("", isOn: $settings.launchAtLogin)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.small)
                }
            }

            // Card 4: Global Shortcuts
            settingsCard {
                HStack {
                    Text("Voice Shortcut")
                        .font(.system(size: 12.5))
                    Spacer()
                    ShortcutRecorderButton(shortcut: $settings.voiceShortcut) {
                        onShortcutsChanged()
                    }
                }

                HStack {
                    Text("Text Shortcut")
                        .font(.system(size: 12.5))
                    Spacer()
                    ShortcutRecorderButton(shortcut: $settings.textShortcut) {
                        onShortcutsChanged()
                    }
                }

                HStack {
                    Text("Open List Shortcut")
                        .font(.system(size: 12.5))
                    Spacer()
                    ShortcutRecorderButton(shortcut: $settings.listShortcut) {
                        onShortcutsChanged()
                    }
                }
            }

            // Bottom-right primary action (only on first run)
            if isFirstRun {
                HStack {
                    Spacer()
                    Button("Get Started") {
                        settings.hasCompletedOnboarding = true
                        onClose()
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.regular)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
        .padding(14)
        .onAppear {
            settings.refreshReadiness()
        }
    }

    @ViewBuilder
    private func settingsCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 10) {
            content()
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func diagnosticRow(
        title: String,
        isReady: Bool,
        readyLabel: String,
        pendingLabel: String,
        accent: Color,
        helpText: String,
        actionTitle: String,
        settingsURL: String
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: isReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 12))
                    .foregroundStyle(isReady ? .green : accent)
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                Spacer()
                Text(isReady ? readyLabel : pendingLabel)
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(isReady ? .green : accent)
            }

            if !isReady {
                HStack(alignment: .center, spacing: 8) {
                    Text(helpText)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Button(actionTitle) {
                        if let url = URL(string: settingsURL) {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.mini)
                }
            }
        }
    }
}

/// Interactive button to record a global keyboard shortcut.
private struct ShortcutRecorderButton: View {
    @Binding var shortcut: HotkeyShortcut
    let onChanged: () -> Void

    @State private var isRecording = false
    @State private var monitor: Any?

    var body: some View {
        Button {
            if isRecording {
                stopRecording()
            } else {
                startRecording()
            }
        } label: {
            Text(isRecording ? "Press shortcut..." : shortcut.displayString)
                .font(.system(size: 12, weight: .medium))
                .frame(minWidth: 96)
        }
        .buttonStyle(.bordered)
        .controlSize(.small)
        .tint(isRecording ? .accentColor : nil)
        .onDisappear {
            stopRecording()
        }
    }

    private func startRecording() {
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            if event.keyCode == 53 { // Esc cancels
                stopRecording()
                return nil
            }
            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            var carbonMods: UInt32 = 0
            if flags.contains(.command) { carbonMods |= UInt32(cmdKey) }
            if flags.contains(.option) { carbonMods |= UInt32(optionKey) }
            if flags.contains(.control) { carbonMods |= UInt32(controlKey) }
            if flags.contains(.shift) { carbonMods |= UInt32(shiftKey) }

            guard carbonMods != 0 else { return nil }
            shortcut = HotkeyShortcut(keyCode: UInt32(event.keyCode), modifiers: carbonMods)
            onChanged()
            stopRecording()
            return nil
        }
    }

    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
            self.monitor = nil
        }
        isRecording = false
    }
}
