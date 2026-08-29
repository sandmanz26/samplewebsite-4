import AppKit
import Carbon.HIToolbox

/// System-wide shortcuts registered through Carbon's `RegisterEventHotKey`.
///
/// Carbon is still the only public API for a hotkey that fires while another
/// app is frontmost and does not require Accessibility permission.
final class HotkeyManager {
    static let shared = HotkeyManager()

    /// Identifies a registered shortcut and what it should do.
    enum Action: UInt32, CaseIterable {
        case quickPaste = 1
        case snippets = 2
        case captureSelection = 3
    }

    private var handlers: [Action: () -> Void] = [:]
    private var hotKeyRefs: [Action: EventHotKeyRef] = [:]
    private var eventHandler: EventHandlerRef?
    private let signature: OSType = 0x434C4650 // 'CLFP'

    private init() {}

    func setHandler(for action: Action, _ handler: @escaping () -> Void) {
        handlers[action] = handler
    }

    /// (Re)registers every shortcut from the current preferences.
    func reloadFromPreferences() {
        installEventHandlerIfNeeded()
        let prefs = Preferences.shared
        register(prefs.quickPasteHotkey, for: .quickPaste)
        register(prefs.snippetsHotkey, for: .snippets)
        register(prefs.captureSelectionHotkey, for: .captureSelection)
    }

    func unregisterAll() {
        for (_, ref) in hotKeyRefs { UnregisterEventHotKey(ref) }
        hotKeyRefs.removeAll()
    }

    private func register(_ combo: KeyCombo?, for action: Action) {
        if let existing = hotKeyRefs.removeValue(forKey: action) {
            UnregisterEventHotKey(existing)
        }
        guard let combo else { return }
        var ref: EventHotKeyRef?
        let hotKeyID = EventHotKeyID(signature: signature, id: action.rawValue)
        let status = RegisterEventHotKey(
            combo.keyCode,
            combo.carbonModifiers,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &ref
        )
        if status == noErr, let ref {
            hotKeyRefs[action] = ref
        } else {
            NSLog("ClipFast: could not register \(combo.displayString) (OSStatus \(status)) — it may be taken by another app.")
        }
    }

    private func installEventHandlerIfNeeded() {
        guard eventHandler == nil else { return }
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        let callback: EventHandlerUPP = { _, event, userData in
            guard let event, let userData else { return OSStatus(eventNotHandledErr) }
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
            let manager = Unmanaged<HotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            manager.handle(id: hotKeyID.id)
            return noErr
        }
        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &spec,
            Unmanaged.passUnretained(self).toOpaque(),
            &eventHandler
        )
    }

    private func handle(id: UInt32) {
        guard let action = Action(rawValue: id), let handler = handlers[action] else { return }
        DispatchQueue.main.async(execute: handler)
    }
}
