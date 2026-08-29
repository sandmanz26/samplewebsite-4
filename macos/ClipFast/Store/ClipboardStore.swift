import AppKit
import Combine
import Foundation

/// Single source of truth for the clipboard history and the saved snippets.
final class ClipboardStore: ObservableObject {
    static let shared = ClipboardStore()

    @Published private(set) var history: [ClipItem] = []
    @Published private(set) var snippets: [Snippet] = []

    private var saveWorkItem: DispatchWorkItem?

    private init() {
        history = Persistence.load([ClipItem].self, from: Persistence.historyURL) ?? []
        snippets = Persistence.load([Snippet].self, from: Persistence.snippetsURL) ?? []
    }

    // MARK: - History

    /// Inserts a freshly observed clipboard entry, collapsing consecutive duplicates.
    func record(_ item: ClipItem) {
        if let existingIndex = history.firstIndex(where: { $0.hasSamePayload(as: item) }) {
            // Re-copying something already in the list just floats it back to the top.
            var existing = history.remove(at: existingIndex)
            existing.createdAt = item.createdAt
            existing.sourceAppName = item.sourceAppName ?? existing.sourceAppName
            existing.sourceBundleID = item.sourceBundleID ?? existing.sourceBundleID
            history.insert(existing, at: 0)
        } else {
            history.insert(item, at: 0)
        }
        trimHistory()
        scheduleSave()
    }

    func togglePin(_ item: ClipItem) {
        guard let index = history.firstIndex(where: { $0.id == item.id }) else { return }
        history[index].isPinned.toggle()
        // Keep pinned entries grouped at the top so they stay reachable.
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

    /// Removes everything except pinned entries.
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

    // MARK: - Snippets ("add to management")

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

    func markUsed(_ snippet: Snippet) {
        guard let index = snippets.firstIndex(where: { $0.id == snippet.id }) else { return }
        snippets[index].useCount += 1
        scheduleSave()
    }

    func filteredSnippets(query: String) -> [Snippet] {
        snippets.filter { $0.matches(query) }
    }

    /// Every tag currently in use, for the sidebar filter.
    var allTags: [String] {
        Array(Set(snippets.flatMap(\.tags))).sorted()
    }

    // MARK: - Persistence

    /// Coalesces bursts of edits into one write.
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
