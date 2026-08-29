import AppKit
import Foundation

/// The kind of payload a clipboard entry carries.
enum ClipKind: String, Codable {
    case text
    case url
    case image
    case file
}

/// A single entry in the clipboard history.
struct ClipItem: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var kind: ClipKind
    /// Plain-text payload. For `.image` this holds a human readable placeholder.
    var text: String
    /// PNG payload, only present for `.image`.
    var imageData: Data?
    var sourceAppName: String?
    var sourceBundleID: String?
    var createdAt: Date = Date()
    var isPinned: Bool = false

    /// A single-line label suitable for a narrow list row.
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

    /// Secondary line: character/line counts plus origin app.
    var subtitle: String {
        var parts: [String] = []
        switch kind {
        case .image:
            parts.append("Image")
        case .url:
            parts.append("Link")
        case .file:
            parts.append("File")
        case .text:
            let lines = text.components(separatedBy: .newlines).count
            parts.append(lines > 1 ? "\(text.count) chars · \(lines) lines" : "\(text.count) chars")
        }
        if let app = sourceAppName, !app.isEmpty { parts.append(app) }
        parts.append(Self.relativeFormatter.localizedString(for: createdAt, relativeTo: Date()))
        return parts.joined(separator: " · ")
    }

    var systemImageName: String {
        switch kind {
        case .text: return "text.alignleft"
        case .url: return "link"
        case .image: return "photo"
        case .file: return "doc"
        }
    }

    /// True when the two entries hold the same payload, used to de-duplicate.
    func hasSamePayload(as other: ClipItem) -> Bool {
        guard kind == other.kind else { return false }
        if kind == .image { return imageData == other.imageData }
        return text == other.text
    }

    private static let relativeFormatter: RelativeDateTimeFormatter = {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter
    }()
}

/// A curated entry the user deliberately saved ("add to management").
struct Snippet: Identifiable, Codable, Hashable {
    var id: UUID = UUID()
    var title: String
    var content: String
    var tags: [String] = []
    var createdAt: Date = Date()
    var updatedAt: Date = Date()
    var useCount: Int = 0

    /// Derives a short title from arbitrary text when the user did not supply one.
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
