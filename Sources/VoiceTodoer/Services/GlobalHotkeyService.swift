import Carbon.HIToolbox
import Foundation

/// Registra atalhos globais do sistema (ex: Option+Z para voz, Option+X para texto).
@MainActor
final class GlobalHotkeyService {
    enum HotkeyAction: UInt32 {
        case voiceCapture = 1
        case textCapture = 2
        case openList = 3
    }

    private var hotKeyRefs: [EventHotKeyRef?] = []
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: @MainActor (HotkeyAction) -> Void

    init(onTrigger: @escaping @MainActor (HotkeyAction) -> Void) {
        self.onTrigger = onTrigger
    }

    func register(voice: HotkeyShortcut, text: HotkeyShortcut, list: HotkeyShortcut) {
        unregisterAll()
        installHandlerIfNeeded()
        registerHotKey(id: HotkeyAction.voiceCapture.rawValue, keyCode: voice.keyCode, modifiers: voice.modifiers)
        registerHotKey(id: HotkeyAction.textCapture.rawValue, keyCode: text.keyCode, modifiers: text.modifiers)
        registerHotKey(id: HotkeyAction.openList.rawValue, keyCode: list.keyCode, modifiers: list.modifiers)
    }

    private func unregisterAll() {
        for ref in hotKeyRefs {
            if let ref {
                UnregisterEventHotKey(ref)
            }
        }
        hotKeyRefs.removeAll()
    }

    private func installHandlerIfNeeded() {
        guard eventHandlerRef == nil else { return }
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let userData = Unmanaged.passUnretained(self).toOpaque()
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, event, userData in
                guard let event, let userData else { return noErr }
                var hotKeyID = EventHotKeyID()
                let status = GetEventParameter(
                    event,
                    EventParamName(kEventParamDirectObject),
                    EventParamType(typeEventHotKeyID),
                    nil,
                    MemoryLayout<EventHotKeyID>.size,
                    nil,
                    &hotKeyID
                )
                guard status == noErr else { return status }

                let service = Unmanaged<GlobalHotkeyService>.fromOpaque(userData).takeUnretainedValue()
                let rawID = hotKeyID.id
                Task { @MainActor in
                    if let action = HotkeyAction(rawValue: rawID) {
                        service.onTrigger(action)
                    }
                }
                return noErr
            },
            1,
            &eventType,
            userData,
            &eventHandlerRef
        )
    }

    private func registerHotKey(id: UInt32, keyCode: UInt32, modifiers: UInt32) {
        var hotKeyRef: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: OSType(0x56544452), id: id) // "VTDR"
        let status = RegisterEventHotKey(
            keyCode,
            modifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
        if status == noErr {
            hotKeyRefs.append(hotKeyRef)
        }
    }
}
