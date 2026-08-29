import Foundation

/// User-facing settings, stored in the shared App Group defaults so the
/// extension sees the same values.
final class Preferences: ObservableObject {
    static let shared = Preferences()

    private enum Key {
        static let historyLimit = "historyLimit"
        static let captureOnLaunch = "captureOnLaunch"
        static let confirmBeforeDelete = "confirmBeforeDelete"
    }

    private let defaults = AppGroup.defaults

    /// How many unpinned history entries to keep. Pinned entries are exempt.
    @Published var historyLimit: Int {
        didSet { defaults.set(historyLimit, forKey: Key.historyLimit) }
    }

    /// Offer to file the clipboard contents when the app comes to the front.
    ///
    /// iOS never hands the pasteboard to a background app, and reading it
    /// silently raises a system banner — so this only shows a prompt, using
    /// `hasStrings`, which does not count as a read.
    @Published var captureOnLaunch: Bool {
        didSet { defaults.set(captureOnLaunch, forKey: Key.captureOnLaunch) }
    }

    @Published var confirmBeforeDelete: Bool {
        didSet { defaults.set(confirmBeforeDelete, forKey: Key.confirmBeforeDelete) }
    }

    private init() {
        defaults.register(defaults: [
            Key.historyLimit: 200,
            Key.captureOnLaunch: true,
            Key.confirmBeforeDelete: false
        ])
        historyLimit = defaults.integer(forKey: Key.historyLimit)
        captureOnLaunch = defaults.bool(forKey: Key.captureOnLaunch)
        confirmBeforeDelete = defaults.bool(forKey: Key.confirmBeforeDelete)
    }
}
