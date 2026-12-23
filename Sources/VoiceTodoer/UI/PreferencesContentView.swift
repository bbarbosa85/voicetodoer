import AppKit
import SwiftUI

/// Inline Preferences & Initial Setup view rendered directly inside the Menu Bar popover.
struct PreferencesContentView: View {
    @Bindable var settings: AppSettings
    let isFirstRun: Bool
    let onClose: () -> Void
    let onRetentionChanged: () -> Void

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

            // Card 1: Preferences (all controls right-aligned)
            VStack(spacing: 10) {
                HStack {
                    Text("Dictation Language")
                        .font(.system(size: 12.5))
                    Spacer()
                    Picker("", selection: $settings.selectedLocaleIdentifier) {
                        ForEach(DictationLanguageOption.presets) { option in
                            Text(option.displayName).tag(option.id)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 185, alignment: .trailing)
                }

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
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(Color.primary.opacity(0.04))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(Color.primary.opacity(0.08), lineWidth: 1)
            )

            // Card 2: Unified Permissions & Local AI Diagnostics Card
            VStack(alignment: .leading, spacing: 10) {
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

                HStack {
                    Text("Local Capabilities")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Check Again") {
                        settings.refreshReadiness()
                    }
                    .controlSize(.small)
                }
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
