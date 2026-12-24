import SwiftUI

/// Inline About view rendered inside the Menu Bar popover.
struct AboutContentView: View {
    var body: some View {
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
}
