import Foundation

/// The container the app and the share extension both read and write.
///
/// The App Group capability needs a provisioning profile that carries it. So
/// that the project builds and runs with no set-up at all, every accessor falls
/// back to the app's own container when the group is unavailable — the app
/// works on its own, and the share extension starts contributing as soon as the
/// group is enabled for your team.
enum AppGroup {
    static let identifier = "group.com.clipfast.shared"

    /// True when the group container actually resolved.
    static var isAvailable: Bool {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: identifier) != nil
    }

    static var defaults: UserDefaults {
        UserDefaults(suiteName: identifier) ?? .standard
    }

    /// Directory holding the JSON files.
    static var containerURL: URL {
        if let shared = FileManager.default
            .containerURL(forSecurityApplicationGroupIdentifier: identifier) {
            let folder = shared.appendingPathComponent("ClipFast", isDirectory: true)
            try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            return folder
        }
        let fallback = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask)
            .first ?? URL(fileURLWithPath: NSTemporaryDirectory())
        let folder = fallback.appendingPathComponent("ClipFast", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}
