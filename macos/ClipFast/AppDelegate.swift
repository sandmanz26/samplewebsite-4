import AppKit
import SwiftUI

/// Wires up the pieces that have no SwiftUI equivalent: the pasteboard poller,
/// the global hotkeys, and the Services provider behind the right-click menu.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private let servicesProvider = ServicesProvider()

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Registering the provider is what makes the Info.plist NSServices
        // entries actually callable from other apps' contextual menus.
        NSApp.servicesProvider = servicesProvider
        NSUpdateDynamicServices()

        ClipboardMonitor.shared.start()
        registerHotkeys()
    }

    func applicationWillTerminate(_ notification: Notification) {
        HotkeyManager.shared.unregisterAll()
        ClipboardMonitor.shared.stop()
        ClipboardStore.shared.saveNow()
    }

    /// Menu-bar apps have no windows to reopen; keep the Dock click harmless.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag { QuickPastePanelController.shared.show(mode: .history) }
        return true
    }

    private func registerHotkeys() {
        let hotkeys = HotkeyManager.shared

        hotkeys.setHandler(for: .quickPaste) {
            QuickPastePanelController.shared.toggle(mode: .history)
        }

        hotkeys.setHandler(for: .snippets) {
            QuickPastePanelController.shared.toggle(mode: .snippets)
        }

        hotkeys.setHandler(for: .captureSelection) {
            PasteEngine.copyCurrentSelection { text in
                guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    Notifier.show(
                        title: "Nothing to save",
                        body: PasteEngine.isTrustedForAccessibility
                            ? "No text was selected."
                            : "Grant Accessibility permission in Settings ▸ Integration."
                    )
                    return
                }
                let snippet = ClipboardStore.shared.addSnippet(content: text)
                Notifier.show(title: "Saved snippet", body: snippet.title)
            }
        }

        hotkeys.reloadFromPreferences()
    }
}
