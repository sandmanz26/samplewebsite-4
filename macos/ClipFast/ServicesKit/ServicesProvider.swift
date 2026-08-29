import AppKit
import Foundation

/// Backs the macOS **Services** entries declared in `Info.plist`.
///
/// Services are how a menu-bar app gets into the system right-click menu: any
/// app that lets you select text shows these items under
/// *Services* in its contextual menu (and in the app menu).
final class ServicesProvider: NSObject {

    /// Right-click → Services → "Add to ClipFast".
    /// Files the selection at the top of the clipboard history.
    @objc func addToClipFast(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            error.pointee = "ClipFast could not read the selected text." as NSString
            return
        }
        let frontmost = NSWorkspace.shared.frontmostApplication
        var item = ClipItem(kind: text.hasPrefix("http") ? .url : .text, text: text)
        item.sourceAppName = frontmost?.localizedName
        item.sourceBundleID = frontmost?.bundleIdentifier
        ClipboardStore.shared.record(item)
        Notifier.show(title: "Added to ClipFast", body: item.preview)
    }

    /// Right-click → Services → "Save as ClipFast Snippet".
    /// Adds the selection to the managed snippet library rather than history.
    @objc func saveAsSnippet(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        guard let text = pasteboard.string(forType: .string), !text.isEmpty else {
            error.pointee = "ClipFast could not read the selected text." as NSString
            return
        }
        let snippet = ClipboardStore.shared.addSnippet(content: text)
        Notifier.show(title: "Saved snippet", body: snippet.title)
    }

    /// Right-click → Services → "Paste Latest from ClipFast".
    /// Replaces the selection with the most recent history entry.
    @objc func pasteLatest(
        _ pasteboard: NSPasteboard,
        userData: String?,
        error: AutoreleasingUnsafeMutablePointer<NSString>
    ) {
        guard let latest = ClipboardStore.shared.history.first(where: { $0.kind != .image }) else {
            error.pointee = "ClipFast has no text entry to paste." as NSString
            return
        }
        pasteboard.clearContents()
        pasteboard.setString(latest.text, forType: .string)
    }
}

/// Thin wrapper over `UNUserNotificationCenter` that degrades to a no-op when
/// notifications are not authorised, so callers never have to care.
enum Notifier {
    static func show(title: String, body: String) {
        NSSound(named: "Tink")?.play()
        NotificationPresenter.shared.present(title: title, body: body)
    }
}
