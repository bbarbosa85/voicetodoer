import Foundation
import Observation
import Speech

#if canImport(FoundationModels)
import FoundationModels
#endif

struct DictationLanguageOption: Identifiable, Hashable, Sendable {
    let id: String // locale identifier (ex: "pt-BR")
    let displayName: String

    static let presets: [DictationLanguageOption] = [
        DictationLanguageOption(id: "pt-BR", displayName: "Português (Brasil)"),
        DictationLanguageOption(id: "en-US", displayName: "English (US)"),
        DictationLanguageOption(id: "es-ES", displayName: "Español (España)"),
        DictationLanguageOption(id: "fr-FR", displayName: "Français (France)"),
        DictationLanguageOption(id: "de-DE", displayName: "Deutsch (Deutschland)")
    ]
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

/// Stores local preferences and checks macOS offline readiness.
@MainActor
@Observable
final class AppSettings {
    private enum Keys {
        static let selectedLocale = "selectedLocaleIdentifier"
        static let hasCompletedOnboarding = "hasCompletedOnboarding"
        static let doneRetentionDays = "doneRetentionDays"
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

    private(set) var isOnDeviceSpeechReady: Bool = false
    private(set) var isLocalLLMReady: Bool = false

    init() {
        let savedLocale = UserDefaults.standard.string(forKey: Keys.selectedLocale) ?? "pt-BR"
        self.selectedLocaleIdentifier = savedLocale
        self.hasCompletedOnboarding = UserDefaults.standard.bool(forKey: Keys.hasCompletedOnboarding)
        if UserDefaults.standard.object(forKey: Keys.doneRetentionDays) != nil {
            self.doneRetentionDays = UserDefaults.standard.integer(forKey: Keys.doneRetentionDays)
        } else {
            self.doneRetentionDays = 2
        }
        refreshReadiness()
    }

    var selectedLanguageName: String {
        DictationLanguageOption.presets.first(where: { $0.id == selectedLocaleIdentifier })?.displayName
            ?? selectedLocaleIdentifier
    }

    func refreshReadiness() {
        let recognizer = SFSpeechRecognizer(locale: Locale(identifier: selectedLocaleIdentifier))
        isOnDeviceSpeechReady = recognizer?.supportsOnDeviceRecognition ?? false

        #if canImport(FoundationModels)
        isLocalLLMReady = SystemLanguageModel.default.isAvailable
        #else
        isLocalLLMReady = false
        #endif
    }
}
