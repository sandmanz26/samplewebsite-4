import Combine
import Foundation

/// Single source of truth for the clipboard history and the snippet library.
///
/// Shared with the share extension, which runs in its own process. Because of
/// that both sides re-read from disk before writing, so an entry added from the
/// share sheet is not lost when the app writes next.
final class ClipboardStore: ObservableObject {
    static let shared = ClipboardStore()

    @Published private(set) var history: [ClipItem] = []
    @Published private(set) var snippets: [Snippet] = []

    private var saveWorkItem: DispatchWorkItem?

    private init() {
        reload()
    }

    /// Re-reads both files. Called on launch and whenever the app returns to
    /// the foreground, so shares made while the app was suspended show up.
    func reload() {
        history = Persistence.load([ClipItem].self, from: Persistence.historyURL) ?? []
        snippets = Persistence.load([Snippet].self, from: Persistence.snippetsURL) ?? []
    }

    // MARK: - History

    @discardableResult
    func record(_ item: ClipItem) -> ClipItem {
        if let existingIndex = history.firstIndex(where: { $0.hasSamePayload(as: item) }) {
            // Re-copying something already in the list floats it back to the top.
            var existing = history.remove(at: existingIndex)
            existing.createdAt = item.createdAt
            existing.source = item.source ?? existing.source
            history.insert(existing, at: 0)
            trimHistory()
            scheduleSave()
            return existing
        }
        history.insert(item, at: 0)
        trimHistory()
        scheduleSave()
        return item
    }

    func togglePin(_ item: ClipItem) {
        guard let index = history.firstIndex(where: { $0.id == item.id }) else { return }
        history[index].isPinned.toggle()
        history.sort { lhs, rhs in
            if lhs.isPinned != rhs.isPinned { return lhs.isPinned }
            return lhs.createdAt > rhs.createdAt
        }
        scheduleSave()
    }

    func delete(_ item: ClipItem) {
        history.removeAll { $0.id == item.id }
        scheduleSave()
    }

    func deleteHistory(at offsets: IndexSet, in visible: [ClipItem]) {
        let ids = offsets.map { visible[$0].id }
        history.removeAll { ids.contains($0.id) }
        scheduleSave()
    }

    func clearHistory(keepingPinned: Bool = true) {
        history = keepingPinned ? history.filter(\.isPinned) : []
        scheduleSave()
    }

    func filteredHistory(query: String) -> [ClipItem] {
        guard !query.isEmpty else { return history }
        let needle = query.lowercased()
        return history.filter { $0.text.lowercased().contains(needle) }
    }

    private func trimHistory() {
        let limit = max(10, Preferences.shared.historyLimit)
        var unpinnedSeen = 0
        history = history.filter { item in
            if item.isPinned { return true }
            unpinnedSeen += 1
            return unpinnedSeen <= limit
        }
    }

    // MARK: - Snippets

    @discardableResult
    func addSnippet(title: String? = nil, content: String, tags: [String] = []) -> Snippet {
        let snippet = Snippet(
            title: title?.isEmpty == false ? title! : Snippet.makeTitle(from: content),
            content: content,
            tags: tags
        )
        snippets.insert(snippet, at: 0)
        scheduleSave()
        return snippet
    }

    func update(_ snippet: Snippet) {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        var updated = snippet
        updated.updatedAt = Date()
        snippets[index] = updated
        scheduleSave()
    }

    func delete(_ snippet: Snippet) {
        snippets.removeAll { $0.id == snippet.id }
        scheduleSave()
    }

    func deleteSnippets(at offsets: IndexSet, in visible: [Snippet]) {
        let ids = offsets.map { visible[$0].id }
        snippets.removeAll { ids.contains($0.id) }
        scheduleSave()
    }

    func markUsed(_ snippet: Snippet) {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        snippets[index].useCount += 1
        scheduleSave()
    }

    func filteredSnippets(query: String, tag: String? = nil) -> [Snippet] {
        snippets
            .filter { $0.matches(query) }
            .filter { tag == nil || $0.tags.contains(tag!) }
    }

    var allTags: [String] {
        Array(Set(snippets.flatMap(\.tags))).sorted()
    }

    // MARK: - Cross-process writes

    /// Appends to whatever is on disk right now instead of overwriting it with
    /// this process's snapshot. Used by the share extension.
    static func appendFromExtension(item: ClipItem?, snippet: Snippet?) {
        if let item {
            var history = Persistence.load([ClipItem].self, from: Persistence.historyURL) ?? []
            history.removeAll { $0.hasSamePayload(as: item) }
            history.insert(item, at: 0)
            Persistence.save(Array(history.prefix(1000)), to: Persistence.historyURL)
        }
        if let snippet {
            var snippets = Persistence.load([Snippet].self, from: Persistence.snippetsURL) ?? []
            snippets.insert(snippet, at: 0)
            Persistence.save(snippets, to: Persistence.snippetsURL)
        }
    }

    // MARK: - Persistence

    private func scheduleSave() {
        saveWorkItem?.cancel()
        let snapshotHistory = history
        let snapshotSnippets = snippets
        let work = DispatchWorkItem {
            Persistence.save(snapshotHistory, to: Persistence.historyURL)
            Persistence.save(snapshotSnippets, to: Persistence.snippetsURL)
        }
        saveWorkItem = work
        DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + 0.4, execute: work)
    }

    func saveNow() {
        saveWorkItem?.cancel()
        Persistence.save(history, to: Persistence.historyURL)
        Persistence.save(snippets, to: Persistence.snippetsURL)
    }
}
