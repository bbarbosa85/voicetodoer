import Carbon.HIToolbox
import Foundation
import Observation
import ServiceManagement
import Speech

#if canImport(FoundationModels)
import FoundationModels
#endif

struct DictationLanguageOption: Identifiable, Hashable, Sendable {
    let id: String // locale identifier (ex: "pt-BR")
    let displayName: String

    static var systemSupported: [DictationLanguageOption] {
        let locales = SFSpeechRecognizer.supportedLocales().filter { locale in
            SFSpeechRecognizer(locale: locale)?.supportsOnDeviceRecognition == true
        }
        return locales
            .map { locale in
                let name = Locale.current.localizedString(forIdentifier: locale.identifier)
                    ?? locale.identifier
                return DictationLanguageOption(id: locale.identifier, displayName: name)
            }
            .sorted { $0.displayName.localizedCaseInsensitiveCompare($1.displayName) == .orderedAscending }
    }

    static let presets: [DictationLanguageOption] = systemSupported
}

struct DoneRetentionOption: Identifiable, Hashable, Sendable {
    let id: Int // days (0 = never)
    let label: String

    static let presets: [DoneRetentionOption] = [
        DoneRetentionOption(id: 1, label: "1 day"),
        DoneRetentionOption(id: 2, label: "2 days (Default)"),
        DoneRetentionOption(id: 7, label: "7 days"),
        DoneRetentionOption(id: 30, label: "30 days"),
        DoneRetentionOption(id: 0, label: "Never")
    ]
}

struct HotkeyShortcut: Codable, Equatable, Sendable {
    var keyCode: UInt32
    var modifiers: UInt32

    static let defaultVoice = HotkeyShortcut(keyCode: UInt32(kVK_ANSI_Z), modifiers: UInt32(optionKey))
    static let defaultText = HotkeyShortcut(keyCode: UInt32(kVK_ANSI_X), modifiers: UInt32(optionKey))
    static let defaultList = HotkeyShortcut(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(optionKey))

    var displayString: String {
        var result = ""
        if modifiers & UInt32(controlKey) != 0 { result += "⌃" }
        if modifiers & UInt32(optionKey) != 0 { result += "⌥" }
        if modifiers & UInt32(shiftKey) != 0 { result += "⇧" }
        if modifiers & UInt32(cmdKey) != 0 { result += "⌘" }
        result += Self.keyName(for: keyCode)
        return result
    }

    private static func keyName(for keyCode: UInt32) -> String {
        let map: [UInt32: String] = [
            UInt32(kVK_ANSI_A): "A", UInt32(kVK_ANSI_B): "B", UInt32(kVK_ANSI_C): "C",
            UInt32(kVK_ANSI_D): "D", UInt32(kVK_ANSI_E): "E", UInt32(kVK_ANSI_F): "F",
            UInt32(kVK_ANSI_G): "G", UInt32(kVK_ANSI_H): "H", UInt32(kVK_ANSI_I): "I",
            UInt32(kVK_ANSI_J): "J", UInt32(kVK_ANSI_K): "K", UInt32(kVK_ANSI_L): "L",
            UInt32(kVK_ANSI_M): "M", UInt32(kVK_ANSI_N): "N", UInt32(kVK_ANSI_O): "O",
            UInt32(kVK_ANSI_P): "P", UInt32(kVK_ANSI_Q): "Q", UInt32(kVK_ANSI_R): "R",
            UInt32(kVK_ANSI_S): "S", UInt32(kVK_ANSI_T): "T", UInt32(kVK_ANSI_U): "U",
            UInt32(kVK_ANSI_V): "V", UInt32(kVK_ANSI_W): "W", UInt32(kVK_ANSI_X): "X",
            UInt32(kVK_ANSI_Y): "Y", UInt32(kVK_ANSI_Z): "Z",
            UInt32(kVK_ANSI_0): "0", UInt32(kVK_ANSI_1): "1", UInt32(kVK_ANSI_2): "2",
            UInt32(kVK_ANSI_3): "3", UInt32(kVK_ANSI_4): "4", UInt32(kVK_ANSI_5): "5",
            UInt32(kVK_ANSI_6): "6", UInt32(kVK_ANSI_7): "7", UInt32(kVK_ANSI_8): "8",
            UInt32(kVK_ANSI_9): "9", UInt32(kVK_Space): "Space"
        ]
        return map[keyCode] ?? "Key\(keyCode)"
    }
}

/// Stores local preferences and checks macOS offline readiness.
@MainActor
@Observable
final class AppSettings {
    private enum Keys {
        static let selectedLocale = "selectedLocaleIdentifier"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let doneRetentionDays = "doneRetentionDays"
        static let voiceShortcut = "voiceShortcut"
        static let textShortcut = "textShortcut"
        static let listShortcut = "listShortcut"
    }

    var selectedLocaleIdentifier: String {
        didSet {
            UserDefaults.standard.set(selectedLocaleIdentifier, forKey: Keys.selectedLocale)
            refreshReadiness()
        }
    }

    var hasCompletedOnboarding: Bool {
        didSet {
            UserDefaults.standard.set(hasCompletedOnboarding, forKey: Keys.hasCompletedOnboarding)
        }
    }

    /// Number of days to keep Done tasks before auto-removing (0 = never).
    var doneRetentionDays: Int {
        didSet {
            UserDefaults.standard.set(doneRetentionDays, forKey: Keys.doneRetentionDays)
        }
    }

    var voiceShortcut: HotkeyShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(voiceShortcut) {
                UserDefaults.standard.set(data, forKey: Keys.voiceShortcut)
            }
        }
    }

    var textShortcut: HotkeyShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(textShortcut) {
                UserDefaults.standard.set(data, forKey: Keys.textShortcut)
            }
        }
    }

    var listShortcut: HotkeyShortcut {
        didSet {
            if let data = try? JSONEncoder().encode(listShortcut) {
                UserDefaults.standard.set(data, forKey: Keys.listShortcut)
            }
        }
    }

    var launchAtLogin: Bool {
        didSet {
            updateLaunchAtLogin(launchAtLogin)
        }
    }

    private(set) var isMicrophoneReady: Bool = false
    private(set) var isSpeechPermissionReady: Bool = false
    private(set) var isOnDeviceSpeechReady: Bool = false
    private(set) var isLocalLLMReady: Bool = false

    init() {
        let savedLocale = UserDefaults.standard.string(forKey: Keys.selectedLocale) ?? "system"
        self.selectedLocaleIdentifier = savedLocale
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Keys.hasCompletedOnboarding)
        if UserDefaults.standard.object(forKey: Keys.doneRetentionDays) != nil {
            self.doneRetentionDays = UserDefaults.standard.integer(forKey: Keys.doneRetentionDays)
        } else {
            self.doneRetentionDays = 2
        }

        if let vData = UserDefaults.standard.data(forKey: Keys.voiceShortcut),
           let decoded = try? JSONDecoder().decode(HotkeyShortcut.self, from: vData) {
            self.voiceShortcut = decoded
        } else {
            self.voiceShortcut = .defaultVoice
        }

        if let tData = UserDefaults.standard.data(forKey: Keys.textShortcut),
           let decoded = try? JSONDecoder().decode(HotkeyShortcut.self, from: tData) {
            self.textShortcut = decoded
        } else {
            self.textShortcut = .defaultText
        }

        if let lData = UserDefaults.standard.data(forKey: Keys.listShortcut),
           let decoded = try? JSONDecoder().decode(HotkeyShortcut.self, from: lData) {
            self.listShortcut = decoded
        } else {
            self.listShortcut = .defaultList
        }

        self.launchAtLogin = (SMAppService.mainApp.status == .enabled)
        refreshReadiness()
    }

    var effectiveLocaleIdentifier: String {
        if selectedLocaleIdentifier == "system" {
            return Locale.preferredLanguages.first ?? Locale.current.identifier
        }
        return selectedLocaleIdentifier
    }

    var selectedLanguageName: String {
        DictationLanguageOption.presets.first(where: { $0.id == selectedLocaleIdentifier })?.displayName
            ?? selectedLocaleIdentifier
    }

    func refreshReadiness() {
        isMicrophoneReady = AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
        isSpeechPermissionReady = SFSpeechRecognizer.authorizationStatus() == .authorized

        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: effectiveLocaleIdentifier))
        isOnDeviceSpeechReady = (recognizer?.isAvailable == true) && (recognizer?.supportsOnDeviceRecognition == true)

        #if canImport(FoundationModels)
        isLocalLLMReady = SystemLanguageModel.default.isAvailable
        #else
        isLocalLLMReady = false
        #endif
    }

    private func updateLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
        } catch {
            // Ignora falha silenciosa se não estiver rodando como bundle .app
        }
    }
}
