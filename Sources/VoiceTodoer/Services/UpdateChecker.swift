import AppKit
import Foundation
import Observation
import SwiftUI

/// Checks GitHub Releases for newer versions of VoiceTodoer and opens the latest DMG download.
@MainActor
@Observable
final class UpdateChecker {
    static let shared = UpdateChecker()

    private(set) var isChecking = false
    private(set) var updateAvailable = false
    private(set) var latestVersion: String?
    private(set) var downloadURL: URL?

    private let releasesAPI = URL(string: "https://api.github.com/repos/bbarbosa85/voicetodoer/releases/latest")!
    private let fallbackDownloadURL = URL(string: "https://github.com/bbarbosa85/voicetodoer/releases/latest/download/VoiceTodoer.dmg")!

    private var hasCheckedOnLaunch = false

    var currentVersion: String {
        Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0.2.0"
    }

    func checkOnLaunchIfNeeded() {
        guard !hasCheckedOnLaunch else { return }
        hasCheckedOnLaunch = true
        Task {
            await checkForUpdates(manual: false)
        }
    }

    func checkForUpdates(manual: Bool) async {
        guard !isChecking else { return }
        isChecking = true
        defer { isChecking = false }

        do {
            var request = URLRequest(url: releasesAPI, cachePolicy: .reloadIgnoringLocalAndRemoteCacheData, timeoutInterval: 10)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")

            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                if manual { showAlert(title: "Could Not Check for Updates", message: "Please try again later.") }
                return
            }

            let release = try JSONDecoder().decode(GitHubRelease.self, from: data)
            let remoteVersion = release.tagName.trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
            latestVersion = remoteVersion
            downloadURL = release.assets.first(where: { $0.name.hasSuffix(".dmg") })?.browserDownloadURL ?? fallbackDownloadURL

            if Self.isVersion(remoteVersion, newerThan: currentVersion) {
                updateAvailable = true
                if manual {
                    promptToDownload(version: remoteVersion)
                }
            } else {
                updateAvailable = false
                if manual {
                    showAlert(
                        title: "You're Up to Date",
                        message: "VoiceTodoer \(currentVersion) is the latest version."
                    )
                }
            }
        } catch {
            if manual {
                showAlert(title: "Could Not Check for Updates", message: error.localizedDescription)
            }
        }
    }

    func openDownload() {
        let url = downloadURL ?? fallbackDownloadURL
        Task {
            await downloadAndInstall(from: url)
        }
    }

    private func downloadAndInstall(from url: URL) async {
        do {
            let (tempFileURL, response) = try await URLSession.shared.download(from: url)
            guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                NSWorkspace.shared.open(url)
                return
            }

            let dmgURL = FileManager.default.temporaryDirectory.appendingPathComponent("VoiceTodoer-update.dmg")
            try? FileManager.default.removeItem(at: dmgURL)
            try FileManager.default.moveItem(at: tempFileURL, to: dmgURL)

            let mountPoint = FileManager.default.temporaryDirectory.appendingPathComponent("VoiceTodoer-mount-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: mountPoint, withIntermediateDirectories: true)

            let attach = Process()
            attach.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
            attach.arguments = ["attach", dmgURL.path, "-mountpoint", mountPoint.path, "-nobrowse", "-quiet"]
            try attach.run()
            attach.waitUntilExit()

            guard attach.terminationStatus == 0 else {
                NSWorkspace.shared.open(url)
                return
            }

            defer {
                let detach = Process()
                detach.executableURL = URL(fileURLWithPath: "/usr/bin/hdiutil")
                detach.arguments = ["detach", mountPoint.path, "-quiet"]
                try? detach.run()
                detach.waitUntilExit()
                try? FileManager.default.removeItem(at: dmgURL)
                try? FileManager.default.removeItem(at: mountPoint)
            }

            let sourceApp = mountPoint.appendingPathComponent("VoiceTodoer.app")
            let targetApp = Bundle.main.bundleURL
            guard FileManager.default.fileExists(atPath: sourceApp.path) else {
                NSWorkspace.shared.open(url)
                return
            }

            let backupApp = FileManager.default.temporaryDirectory.appendingPathComponent("VoiceTodoer-old-\(UUID().uuidString).app")
            try? FileManager.default.removeItem(at: backupApp)
            try FileManager.default.moveItem(at: targetApp, to: backupApp)
            do {
                try FileManager.default.copyItem(at: sourceApp, to: targetApp)
                try? FileManager.default.removeItem(at: backupApp)
            } catch {
                try? FileManager.default.moveItem(at: backupApp, to: targetApp)
                showAlert(title: "Update Failed", message: error.localizedDescription)
                return
            }

            let relaunch = Process()
            relaunch.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            relaunch.arguments = ["-n", targetApp.path]
            try? relaunch.run()
            NSApp.terminate(nil)
        } catch {
            NSWorkspace.shared.open(url)
        }
    }

    private var updateWindow: NSWindow?

    func promptToDownload(version: String) {
        presentCenteredDialog(
            title: "Update Available (v\(version))",
            message: "A newer version of VoiceTodoer is available. Download the latest DMG to update.",
            primaryTitle: "Download & Install",
            secondaryTitle: "Later",
            onPrimary: { [weak self] in self?.openDownload() }
        )
    }

    private func showAlert(title: String, message: String) {
        presentCenteredDialog(
            title: title,
            message: message,
            primaryTitle: "OK",
            secondaryTitle: nil,
            onPrimary: {}
        )
    }

    private func presentCenteredDialog(
        title: String,
        message: String,
        primaryTitle: String,
        secondaryTitle: String?,
        onPrimary: @escaping () -> Void
    ) {
        updateWindow?.close()

        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 190),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.title = "VoiceTodoer"
        window.isReleasedWhenClosed = false
        window.level = .floating

        let view = UpdateDialogView(
            title: title,
            message: message,
            primaryTitle: primaryTitle,
            secondaryTitle: secondaryTitle,
            onPrimary: { [weak window] in
                window?.close()
                onPrimary()
            },
            onSecondary: { [weak window] in
                window?.close()
            }
        )
        window.contentViewController = NSHostingController(rootView: view)
        window.center()
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
        self.updateWindow = window
    }

    nonisolated static func isVersion(_ remote: String, newerThan local: String) -> Bool {
        let rParts = remote.split(separator: ".").compactMap { Int($0) }
        let lParts = local.split(separator: ".").compactMap { Int($0) }
        let count = max(rParts.count, lParts.count)
        for i in 0..<count {
            let r = i < rParts.count ? rParts[i] : 0
            let l = i < lParts.count ? lParts[i] : 0
            if r != l { return r > l }
        }
        return false
    }
}

private struct UpdateDialogView: View {
    let title: String
    let message: String
    let primaryTitle: String
    let secondaryTitle: String?
    let onPrimary: () -> Void
    let onSecondary: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .frame(width: 44, height: 44)

            Text(title)
                .font(.system(size: 14, weight: .semibold))
                .multilineTextAlignment(.center)

            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            HStack(spacing: 10) {
                if let secondaryTitle {
                    Button(secondaryTitle, action: onSecondary)
                        .keyboardShortcut(.escape, modifiers: [])
                }
                Button(primaryTitle, action: onPrimary)
                    .buttonStyle(.borderedProminent)
                    .keyboardShortcut(.defaultAction)
            }
            .padding(.top, 4)
        }
        .padding(20)
        .frame(width: 320)
    }
}

private struct GitHubRelease: Decodable {
    let tagName: String
    let assets: [GitHubAsset]

    enum CodingKeys: String, CodingKey {
        case tagName = "tag_name"
        case assets
    }
}

private struct GitHubAsset: Decodable {
    let name: String
    let browserDownloadURL: URL

    enum CodingKeys: String, CodingKey {
        case name
        case browserDownloadURL = "browser_download_url"
    }
}
