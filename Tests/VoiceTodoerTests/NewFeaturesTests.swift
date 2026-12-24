import Carbon.HIToolbox
import Testing
@testable import VoiceTodoer

@Suite("New Features Tests")
struct NewFeaturesTests {
    @Test("Semantic version comparison for UpdateChecker")
    func updateCheckerVersionComparison() {
        #expect(UpdateChecker.isVersion("0.2.1", newerThan: "0.2.0"))
        #expect(UpdateChecker.isVersion("1.0.0", newerThan: "0.9.9"))
        #expect(UpdateChecker.isVersion("0.3", newerThan: "0.2.9"))
        #expect(!UpdateChecker.isVersion("0.2.0", newerThan: "0.2.0"))
        #expect(!UpdateChecker.isVersion("0.1.9", newerThan: "0.2.0"))
    }

    @Test("Default HotkeyShortcut display strings")
    func defaultShortcutsDisplay() {
        #expect(HotkeyShortcut.defaultVoice.displayString == "⌥Z")
        #expect(HotkeyShortcut.defaultText.displayString == "⌥X")
        #expect(HotkeyShortcut.defaultList.displayString == "⌥A")

        let custom = HotkeyShortcut(
            keyCode: UInt32(kVK_ANSI_S),
            modifiers: UInt32(cmdKey | shiftKey)
        )
        #expect(custom.displayString == "⇧⌘S")
    }
}
