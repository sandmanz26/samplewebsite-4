import Foundation

/// The kind of payload a clipboard entry carries.
enum ClipKind: String, Codable {
    case text
    case url
    case image
}

/// A single entry in the clipboard history.
struct ClipItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var kind: ClipKind
    var text: String
    /// PNG payload, only present for `.image`.
    var imageData: Data?
    /// Where it came from: the app name on macOS, the share source on iOS.
    var source: String?
    var createdAt: Date = Date()
    var isPinned: Bool = false

    var preview: String {
        switch kind {
        case .image:
            return "Image — \(ByteCountFormatter.string(fromByteCount: Int64(imageData?.count ?? 0), countStyle: .file))"
        default:
            let collapsed = text
                .replacingOccurrences(of: "\n", with: " ")
                .replacingOccurrences(of: "\t", with: " ")
                .trimmingCharacters(in: .whitespacesAndNewlines)
            return collapsed.isEmpty ? "(empty)" : collapsed
        }
    }

    var subtitle: String {
        var parts: [String] = []
        switch kind {
        case .image: parts.append("Image")
        case .url: parts.append("Link")
        case .text:
            let lines = text.components(separatedBy: .newlines).count
            parts.append(lines > 1 ? "\(text.count) chars · \(lines) lines" : "\(text.count) chars")
        }
        if let source, !source.isEmpty { parts.append(source) }
        parts.append(Self.relativeFormatter.localizedString(for: createdAt, relativeTo: Date()))
        return parts.joined(separator: " · ")
    }

    var systemImageName: String {
        switch kind {
        case .text: return "text.alignleft"
        case .url: return "link"
        case .image: return "photo"
        }
    }

    func hasSamePayload(as other: ClipItem) -> Bool {
        guard kind == other.kind else { return false }
        if kind == .image { return imageData == other.imageData }
        return text == other.text
    }

    /// Classifies raw text so links get their own icon.
    static func make(from text: String, source: String? = nil) -> ClipItem {
        let looksLikeURL = text.hasPrefix("http://")
            || text.hasPrefix("https://")
            || text.hasPrefix("mailto:")
        return ClipItem(kind: looksLikeURL ? .url : .text, text: text, source: source)
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}

/// A curated entry the user deliberately saved.
struct Snippet: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var content: String
    var tags: [String] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var useCount: Int = 0

    static func makeTitle(from content: String) -> String {
        let firstLine = content
            .components(separatedBy: .newlines)
            .first(where: { !$0.trimmingCharacters(in: .whitespaces).isEmpty })?
            .trimmingCharacters(in: .whitespaces) ?? "Untitled"
        return String(firstLine.prefix(60))
    }

    func matches(_ query: String) -> Bool {
        guard !query.isEmpty else { return true }
        let needle = query.lowercased()
        if title.lowercased().contains(needle) { return true }
        if content.lowercased().contains(needle) { return true }
        return tags.contains { $0.lowercased().contains(needle) }
    }
}
