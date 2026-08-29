import AppKit
import ApplicationServices
import Foundation

/// Writes entries back to the system pasteboard and, optionally, replays ⌘V
/// into whichever app was frontmost before ClipFast took focus.
/// Everything here runs on the main thread: it is only ever driven by AppKit
/// callbacks, SwiftUI actions, and the hotkey handlers.
enum PasteEngine {
    private static let virtualKeyC: CGKeyCode = 8
    private static let virtualKeyV: CGKeyCode = 9

    /// True once the user has granted Accessibility permission, which is what
    /// posting synthetic key events requires.
    static var isTrustedForAccessibility: Bool {
        AXIsProcessTrusted()
    }

    /// Shows the system prompt that deep-links into Privacy & Security settings.
    static func requestAccessibilityPermission() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        _ = AXIsProcessTrustedWithOptions(options)
    }

    // MARK: - Writing

    static func copyToPasteboard(_ item: ClipItem) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        switch item.kind {
        case .image:
            if let data = item.imageData, let image = NSImage(data: data) {
                pasteboard.writeObjects([image])
            }
        case .file:
            let urls = item.text.components(separatedBy: .newlines)
                .filter { !$0.isEmpty }
                .map { URL(fileURLWithPath: $0) as NSURL }
            if urls.isEmpty {
                pasteboard.setString(item.text, forType: .string)
            } else {
                pasteboard.writeObjects(urls)
            }
        case .text, .url:
            pasteboard.setString(item.text, forType: .string)
        }
        ClipboardMonitor.shared.ignoreNextChange()
    }

    static func copyToPasteboard(_ text: String) {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
        ClipboardMonitor.shared.ignoreNextChange()
    }

    // MARK: - Pasting

    /// Puts `item` on the pasteboard and, when allowed, pastes it into `target`.
    static func paste(_ item: ClipItem, into target: NSRunningApplication?) {
        copyToPasteboard(item)
        finishPaste(into: target)
    }

    static func paste(_ text: String, into target: NSRunningApplication?) {
        copyToPasteboard(text)
        finishPaste(into: target)
    }

    private static func finishPaste(into target: NSRunningApplication?) {
        guard Preferences.shared.pasteAutomatically, isTrustedForAccessibility else { return }
        target?.activate(options: [])
        // Give the target app a beat to regain focus before replaying the keystroke.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) {
            postCommandKey(virtualKeyV)
        }
    }

    /// Sends ⌘C to the frontmost app and returns the resulting selection.
    ///
    /// Used by the "capture selection" hotkey so the user can file whatever they
    /// have highlighted without copying it by hand first.
    static func copyCurrentSelection(completion: @escaping (String?) -> Void) {
        guard isTrustedForAccessibility else {
            completion(nil)
            return
        }
        let pasteboard = NSPasteboard.general
        let before = pasteboard.changeCount
        postCommandKey(virtualKeyC)
        // ⌘C is delivered asynchronously, so poll briefly for the update
        // rather than reading the pasteboard straight away.
        var attempts = 0
        Timer.scheduledTimer(withTimeInterval: 0.05, repeats: true) { timer in
            attempts += 1
            if pasteboard.changeCount != before {
                timer.invalidate()
                completion(pasteboard.string(forType: .string))
            } else if attempts >= 12 {
                timer.invalidate()
                completion(nil)
            }
        }
    }

    private static func postCommandKey(_ key: CGKeyCode) {
        guard let source = CGEventSource(stateID: .combinedSessionState) else { return }
        source.setLocalEventsFilterDuringSuppressionState(
            [.permitLocalMouseEvents, .permitSystemDefinedEvents],
            state: .eventSuppressionStateSuppressionInterval
        )
        let keyDown = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: true)
        let keyUp = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: false)
        keyDown?.flags = .maskCommand
        keyUp?.flags = .maskCommand
        keyDown?.post(tap: .cghidEventTap)
        keyUp?.post(tap: .cghidEventTap)
    }
}
