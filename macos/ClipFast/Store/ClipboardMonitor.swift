import AppKit
import Foundation

/// Polls `NSPasteboard.general` and files anything new into the store.
///
/// AppKit has no change notification for the pasteboard, so polling
/// `changeCount` is the supported approach. 0.4 s is fast enough to feel
/// instant while staying invisible in Activity Monitor.
final class ClipboardMonitor {
    static let shared = ClipboardMonitor()

    private var timer: Timer?
    private var lastChangeCount: Int = NSPasteboard.general.changeCount
    /// Change count produced by our own writes, so we do not re-record them.
    private var selfChangeCount: Int = -1

    private init() {}

    func start() {
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 0.4, repeats: true) { [weak self] _ in
            self?.poll()
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    /// Call right after writing to the pasteboard ourselves.
    func ignoreNextChange() {
        selfChangeCount = NSPasteboard.general.changeCount
        lastChangeCount = selfChangeCount
    }

    private func poll() {
        guard Preferences.shared.monitorEnabled else { return }
        let pasteboard = NSPasteboard.general
        guard pasteboard.changeCount != lastChangeCount else { return }
        lastChangeCount = pasteboard.changeCount
        guard pasteboard.changeCount != selfChangeCount else { return }

        // Password managers mark their payload as concealed; never store those.
        let concealed = NSPasteboard.PasteboardType("org.nspasteboard.ConcealedType")
        if pasteboard.types?.contains(concealed) == true { return }

        let frontmost = NSWorkspace.shared.frontmostApplication
        if let bundleID = frontmost?.bundleIdentifier,
           Preferences.shared.ignoredBundleIDs.contains(bundleID) {
            return
        }

        guard var item = Self.makeItem(from: pasteboard) else { return }
        item.sourceAppName = frontmost?.localizedName
        item.sourceBundleID = frontmost?.bundleIdentifier
        ClipboardStore.shared.record(item)
    }

    /// Converts the current pasteboard contents into a `ClipItem`.
    static func makeItem(from pasteboard: NSPasteboard) -> ClipItem? {
        if let urls = pasteboard.readObjects(forClasses: [NSURL.self], options: nil) as? [URL],
           let first = urls.first, first.isFileURL {
            let names = urls.map(\.path).joined(separator: "\n")
            return ClipItem(kind: .file, text: names)
        }

        if let string = pasteboard.string(forType: .string),
           !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let looksLikeURL = string.hasPrefix("http://")
                || string.hasPrefix("https://")
                || string.hasPrefix("mailto:")
            return ClipItem(kind: looksLikeURL ? .url : .text, text: string)
        }

        if let image = NSImage(pasteboard: pasteboard),
           let tiff = image.tiffRepresentation,
           let bitmap = NSBitmapImageRep(data: tiff),
           let png = bitmap.representation(using: .png, properties: [:]) {
            return ClipItem(kind: .image, text: "Image", imageData: png)
        }

        return nil
    }
}
