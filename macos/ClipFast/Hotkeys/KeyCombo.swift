import AppKit
import Carbon.HIToolbox

/// A key plus its modifiers, stored as the virtual key code so the shortcut
/// keeps working across keyboard layouts.
struct KeyCombo: Codable, Hashable {
    var keyCode: UInt32
    /// Raw value of `NSEvent.ModifierFlags` restricted to the device-independent mask.
    var modifierFlags: UInt

    var cocoaFlags: NSEvent.ModifierFlags {
        NSEvent.ModifierFlags(rawValue: modifierFlags)
    }

    /// Carbon expects its own modifier constants rather than Cocoa's.
    var carbonModifiers: UInt32 {
        var result: UInt32 = 0
        if cocoaFlags.contains(.command) { result |= UInt32(cmdKey) }
        if cocoaFlags.contains(.option) { result |= UInt32(optionKey) }
        if cocoaFlags.contains(.control) { result |= UInt32(controlKey) }
        if cocoaFlags.contains(.shift) { result |= UInt32(shiftKey) }
        return result
    }

    /// Human readable form, e.g. `⌘⇧V`.
    var displayString: String {
        var result = ""
        if cocoaFlags.contains(.control) { result += "⌃" }
        if cocoaFlags.contains(.option) { result += "⌥" }
        if cocoaFlags.contains(.shift) { result += "⇧" }
        if cocoaFlags.contains(.command) { result += "⌘" }
        result += Self.name(for: keyCode)
        return result
    }

    static func from(event: NSEvent) -> KeyCombo? {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
            .intersection([.command, .option, .control, .shift])
        // Require at least one non-shift modifier so we never steal plain typing.
        guard !flags.subtracting(.shift).isEmpty else { return nil }
        return KeyCombo(keyCode: UInt32(event.keyCode), modifierFlags: flags.rawValue)
    }

    static let defaultQuickPaste = KeyCombo(
        keyCode: UInt32(kVK_ANSI_V),
        modifierFlags: NSEvent.ModifierFlags([.command, .shift]).rawValue
    )
    static let defaultSnippets = KeyCombo(
        keyCode: UInt32(kVK_ANSI_S),
        modifierFlags: NSEvent.ModifierFlags([.command, .shift, .option]).rawValue
    )
    static let defaultCaptureSelection = KeyCombo(
        keyCode: UInt32(kVK_ANSI_C),
        modifierFlags: NSEvent.ModifierFlags([.command, .shift, .option]).rawValue
    )

    /// Maps the common virtual key codes onto printable names.
    private static func name(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Escape: return "⎋"
        case kVK_Delete: return "⌫"
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_Grave: return "`"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        default: return "Key \(keyCode)"
        }
    }
}
