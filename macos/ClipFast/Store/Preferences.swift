import Foundation
import ServiceManagement

/// User-facing settings, mirrored into `UserDefaults`.
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private enum Key {
        static let historyLimit = "historyLimit"
        static let monitorEnabled = "monitorEnabled"
        static let pasteAutomatically = "pasteAutomatically"
        static let ignoredBundleIDs = "ignoredBundleIDs"
        static let quickPasteHotkey = "quickPasteHotkey"
        static let snippetsHotkey = "snippetsHotkey"
        static let captureSelectionHotkey = "captureSelectionHotkey"
        static let launchAtLogin = "launchAtLogin"
    }

    private let defaults = UserDefaults.standard

    /// How many *unpinned* entries to keep. Pinned entries are never trimmed.
    @Published var historyLimit: Int {
        didSet { defaults.set(historyLimit, forKey: Key.historyLimit) }
    }

    /// Master switch for the pasteboard poller.
    @Published var monitorEnabled: Bool {
        didSet { defaults.set(monitorEnabled, forKey: Key.monitorEnabled) }
    }

    /// When on, choosing an entry also sends ⌘V to the previously active app.
    @Published var pasteAutomatically: Bool {
        didSet { defaults.set(pasteAutomatically, forKey: Key.pasteAutomatically) }
    }

    /// Bundle identifiers whose copies are never recorded (password managers etc).
    @Published var ignoredBundleIDs: [String] {
        didSet { defaults.set(ignoredBundleIDs, forKey: Key.ignoredBundleIDs) }
    }

    @Published var quickPasteHotkey: KeyCombo? {
        didSet { store(quickPasteHotkey, forKey: Key.quickPasteHotkey) }
    }

    @Published var snippetsHotkey: KeyCombo? {
        didSet { store(snippetsHotkey, forKey: Key.snippetsHotkey) }
    }

    /// Copies the current selection (⌘C) and immediately files it as a snippet.
    @Published var captureSelectionHotkey: KeyCombo? {
        didSet { store(captureSelectionHotkey, forKey: Key.captureSelectionHotkey) }
    }

    @Published var launchAtLogin: Bool {
        didSet {
            defaults.set(launchAtLogin, forKey: Key.launchAtLogin)
            applyLaunchAtLogin()
        }
    }

    private init() {
        defaults.register(defaults: [
            Key.historyLimit: 200,
            Key.monitorEnabled: true,
            Key.pasteAutomatically: true,
            Key.ignoredBundleIDs: ["com.agilebits.onepassword7", "com.1password.1password", "com.apple.keychainaccess"],
            Key.launchAtLogin: false
        ])

        historyLimit = defaults.integer(forKey: Key.historyLimit)
        monitorEnabled = defaults.bool(forKey: Key.monitorEnabled)
        pasteAutomatically = defaults.bool(forKey: Key.pasteAutomatically)
        ignoredBundleIDs = defaults.stringArray(forKey: Key.ignoredBundleIDs) ?? []
        launchAtLogin = defaults.bool(forKey: Key.launchAtLogin)

        quickPasteHotkey = Preferences.read(Key.quickPasteHotkey, from: defaults) ?? KeyCombo.defaultQuickPaste
        snippetsHotkey = Preferences.read(Key.snippetsHotkey, from: defaults) ?? KeyCombo.defaultSnippets
        captureSelectionHotkey = Preferences.read(Key.captureSelectionHotkey, from: defaults) ?? KeyCombo.defaultCaptureSelection
    }

    private func store(_ combo: KeyCombo?, forKey key: String) {
        guard let combo, let data = try? JSONEncoder().encode(combo) else {
            defaults.removeObject(forKey: key)
            return
        }
        defaults.set(data, forKey: key)
    }

    private static func read(_ key: String, from defaults: UserDefaults) -> KeyCombo? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(KeyCombo.self, from: data)
    }

    private func applyLaunchAtLogin() {
        do {
            if launchAtLogin {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("ClipFast: could not update login item — \(error.localizedDescription)")
        }
    }
}
