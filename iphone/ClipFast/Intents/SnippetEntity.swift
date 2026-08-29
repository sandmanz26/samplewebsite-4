import AppIntents
import Foundation

/// Exposes snippets to the Shortcuts app and Siri so they can be picked as a
/// parameter ("Copy Snippet ▸ Email signature").
struct SnippetEntity: AppEntity, Identifiable {
    var id: UUID
    var title: String
    var content: String

    static var typeDisplayRepresentation: TypeDisplayRepresentation {
        TypeDisplayRepresentation(name: "Snippet")
    }

    static var defaultQuery = SnippetQuery()

    var displayRepresentation: DisplayRepresentation {
        DisplayRepresentation(
            title: "\(title)",
            subtitle: "\(String(content.prefix(60)))"
        )
    }

    init(id: UUID, title: String, content: String) {
        self.id = id
        self.title = title
        self.content = content
    }

    init(_ snippet: Snippet) {
        self.init(id: snippet.id, title: snippet.title, content: snippet.content)
    }
}

struct SnippetQuery: EntityQuery {
    /// Reads straight from disk: an intent can run while the app is not
    /// otherwise in memory.
    private var snippets: [Snippet] {
        Persistence.load([Snippet].self, from: Persistence.snippetsURL) ?? []
    }

    func entities(for identifiers: [SnippetEntity.ID]) async throws -> [SnippetEntity] {
        snippets
            .filter { identifiers.contains($0.id) }
            .map(SnippetEntity.init)
    }

    func suggestedEntities() async throws -> [SnippetEntity] {
        snippets
            .sorted { $0.useCount > $1.useCount }
            .prefix(20)
            .map(SnippetEntity.init)
    }
}

extension SnippetQuery: EntityStringQuery {
    func entities(matching string: String) async throws -> [SnippetEntity] {
        snippets
            .filter { $0.matches(string) }
            .map(SnippetEntity.init)
    }
}
