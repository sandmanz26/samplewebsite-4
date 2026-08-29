import AppKit
import SwiftUI

/// The full window for managing clipboard history and the snippet library.
struct ManagerView: View {
    @EnvironmentObject private var store: ClipboardStore
    /// `List` selection is always optional; `section` folds `nil` back to History.
    @State private var sidebarSelection: ManagerSection? = .history
    @State private var query = ""
    @State private var selectedClipID: ClipItem.ID?
    @State private var selectedSnippetID: Snippet.ID?

    private var section: ManagerSection { sidebarSelection ?? .history }

    var body: some View {
        NavigationSplitView {
            List(selection: $sidebarSelection) {
                Section("Library") {
                    Label("History", systemImage: "clock.arrow.circlepath")
                        .tag(ManagerSection.history)
                    Label("Pinned", systemImage: "pin")
                        .tag(ManagerSection.pinned)
                    Label("Snippets", systemImage: "tray.full")
                        .tag(ManagerSection.snippets)
                }
                if !store.allTags.isEmpty {
                    Section("Tags") {
                        ForEach(store.allTags, id: \.self) { tag in
                            Label(tag, systemImage: "number")
                                .tag(ManagerSection.tag(tag))
                        }
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 170, ideal: 190, max: 260)
        } detail: {
            Group {
                switch section {
                case .snippets, .tag:
                    SnippetManagerPane(
                        query: query,
                        tagFilter: section.tagValue,
                        selection: $selectedSnippetID
                    )
                case .history, .pinned:
                    HistoryManagerPane(
                        query: query,
                        pinnedOnly: section == .pinned,
                        selection: $selectedClipID
                    )
                }
            }
            .frame(minWidth: 520)
        }
        .searchable(text: $query, placement: .toolbar, prompt: "Search")
        .navigationTitle("ClipFast")
        .toolbar {
            ToolbarItemGroup {
                Button {
                    let snippet = store.addSnippet(title: "New snippet", content: "")
                    sidebarSelection = .snippets
                    selectedSnippetID = snippet.id
                } label: {
                    Label("New Snippet", systemImage: "plus")
                }
                .help("Create an empty snippet")

                Button {
                    store.clearHistory(keepingPinned: true)
                } label: {
                    Label("Clear History", systemImage: "trash")
                }
                .help("Remove every unpinned history entry")
            }
        }
        .frame(minWidth: 760, minHeight: 460)
    }
}

enum ManagerSection: Hashable {
    case history
    case pinned
    case snippets
    case tag(String)

    var tagValue: String? {
        if case let .tag(value) = self { return value }
        return nil
    }
}

// MARK: - History pane

private struct HistoryManagerPane: View {
    @EnvironmentObject private var store: ClipboardStore
    let query: String
    let pinnedOnly: Bool
    @Binding var selection: ClipItem.ID?

    private var items: [ClipItem] {
        let base = store.filteredHistory(query: query)
        return pinnedOnly ? base.filter(\.isPinned) : base
    }

    var body: some View {
        HSplitView {
            List(items, selection: $selection) { item in
                ClipRowView(item: item)
                    .tag(item.id)
                    .contextMenu {
                        Button("Copy") { PasteEngine.copyToPasteboard(item) }
                        Button(item.isPinned ? "Unpin" : "Pin") { store.togglePin(item) }
                        if item.kind != .image {
                            Button("Save as Snippet") { _ = store.addSnippet(content: item.text) }
                        }
                        Divider()
                        Button("Delete", role: .destructive) { store.delete(item) }
                    }
            }
            .frame(minWidth: 260, idealWidth: 320)

            detail
                .frame(minWidth: 260)
        }
    }

    @ViewBuilder
    private var detail: some View {
        if let item = items.first(where: { $0.id == selection }) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(item.subtitle, systemImage: item.systemImageName)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(item.isPinned ? "Unpin" : "Pin") { store.togglePin(item) }
                    Button("Copy") { PasteEngine.copyToPasteboard(item) }
                        .keyboardShortcut("c", modifiers: [.command, .shift])
                }

                if let data = item.imageData, let image = NSImage(data: data) {
                    Image(nsImage: image)
                        .resizable()
                        .aspectRatio(contentMode: .fit)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    ScrollView {
                        Text(item.text)
                            .textSelection(.enabled)
                            .font(.system(size: 12, design: .monospaced))
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }

                if item.kind != .image {
                    Button {
                        let snippet = store.addSnippet(content: item.text)
                        Notifier.show(title: "Saved snippet", body: snippet.title)
                    } label: {
                        Label("Add to Snippets", systemImage: "tray.and.arrow.down")
                    }
                }
            }
            .padding(16)
        } else {
            ContentUnavailableView(
                "Nothing selected",
                systemImage: "doc.on.clipboard",
                description: Text("Pick an entry on the left to see the whole thing.")
            )
        }
    }
}

// MARK: - Snippet pane

private struct SnippetManagerPane: View {
    @EnvironmentObject private var store: ClipboardStore
    let query: String
    let tagFilter: String?
    @Binding var selection: Snippet.ID?

    private var snippets: [Snippet] {
        let base = store.filteredSnippets(query: query)
        guard let tagFilter else { return base }
        return base.filter { $0.tags.contains(tagFilter) }
    }

    var body: some View {
        HSplitView {
            List(snippets, selection: $selection) { snippet in
                SnippetRowView(snippet: snippet)
                    .tag(snippet.id)
                    .contextMenu {
                        Button("Copy") { PasteEngine.copyToPasteboard(snippet.content) }
                        Divider()
                        Button("Delete", role: .destructive) { store.delete(snippet) }
                    }
            }
            .frame(minWidth: 260, idealWidth: 320)

            editor
                .frame(minWidth: 300)
        }
    }

    @ViewBuilder
    private var editor: some View {
        if let snippet = snippets.first(where: { $0.id == selection }) {
            SnippetEditor(snippet: snippet)
                .id(snippet.id)
        } else {
            ContentUnavailableView(
                "No snippet selected",
                systemImage: "tray",
                description: Text("Snippets are the entries you keep for good.")
            )
        }
    }
}

/// Editing form for one snippet. Changes are pushed back into the store as the
/// user types, debounced by the store's own coalesced save.
private struct SnippetEditor: View {
    @EnvironmentObject private var store: ClipboardStore

    @State private var title: String
    @State private var content: String
    @State private var tagText: String
    private let snippet: Snippet

    init(snippet: Snippet) {
        self.snippet = snippet
        _title = State(initialValue: snippet.title)
        _content = State(initialValue: snippet.content)
        _tagText = State(initialValue: snippet.tags.joined(separator: ", "))
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            TextField("Title", text: $title)
                .textFieldStyle(.roundedBorder)
                .font(.headline)

            TextField("Tags, comma separated", text: $tagText)
                .textFieldStyle(.roundedBorder)

            TextEditor(text: $content)
                .font(.system(size: 12, design: .monospaced))
                .frame(minHeight: 180)
                .overlay(
                    RoundedRectangle(cornerRadius: 6).strokeBorder(.separator)
                )

            HStack {
                Text("Used \(snippet.useCount)×")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("Copy") { PasteEngine.copyToPasteboard(content) }
                Button("Delete", role: .destructive) { store.delete(snippet) }
            }
        }
        .padding(16)
        .onChange(of: title) { _, _ in commit() }
        .onChange(of: content) { _, _ in commit() }
        .onChange(of: tagText) { _, _ in commit() }
    }

    private func commit() {
        var updated = snippet
        updated.title = title.isEmpty ? Snippet.makeTitle(from: content) : title
        updated.content = content
        updated.tags = tagText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        store.update(updated)
    }
}
