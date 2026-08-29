import SwiftUI
import UIKit

/// The managed snippet library: entries kept on purpose, with titles and tags.
struct SnippetsView: View {
    @EnvironmentObject private var store: ClipboardStore

    @State private var query = ""
    @State private var selectedTag: String?
    @State private var editing: Snippet?
    @State private var isCreating = false
    @State private var toast: String?

    private var snippets: [Snippet] {
        store.filteredSnippets(query: query, tag: selectedTag)
    }

    var body: some View {
        NavigationStack {
            List {
                if !store.allTags.isEmpty {
                    Section {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: 8) {
                                tagChip(nil, label: "All")
                                ForEach(store.allTags, id: \.self) { tag in
                                    tagChip(tag, label: tag)
                                }
                            }
                            .padding(.vertical, 2)
                        }
                    }
                    .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                }

                if snippets.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "No snippets yet" : "No matches",
                        systemImage: "tray",
                        description: Text(
                            query.isEmpty
                                ? "Snippets are the entries you keep. Add one here, swipe one over from History, or share text into ClipFast."
                                : "Nothing here matches “\(query)”."
                        )
                    )
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(snippets) { snippet in
                        Button {
                            copy(snippet)
                        } label: {
                            SnippetRowView(snippet: snippet)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.delete(snippet)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                            Button {
                                editing = snippet
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            .tint(.gray)
                        }
                        .contextMenu {
                            Button {
                                copy(snippet)
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                            }
                            Button {
                                editing = snippet
                            } label: {
                                Label("Edit", systemImage: "pencil")
                            }
                            ShareLink(item: snippet.content)
                            Button(role: .destructive) {
                                store.delete(snippet)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("Snippets")
            .searchable(text: $query, prompt: "Search snippets")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        isCreating = true
                    } label: {
                        Image(systemName: "plus")
                    }
                    // Works with a hardware keyboard on iPad and iPhone.
                    .keyboardShortcut("n", modifiers: .command)
                }
            }
            .sheet(item: $editing) { snippet in
                SnippetEditorView(snippet: snippet) { updated in
                    store.update(updated)
                }
            }
            .sheet(isPresented: $isCreating) {
                SnippetEditorView(snippet: nil) { created in
                    store.addSnippet(
                        title: created.title,
                        content: created.content,
                        tags: created.tags
                    )
                }
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    ToastView(message: toast)
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
    }

    private func tagChip(_ tag: String?, label: String) -> some View {
        let isSelected = selectedTag == tag
        return Button {
            selectedTag = tag
        } label: {
            Text(label)
                .font(.footnote.weight(.medium))
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    isSelected ? Color.accentColor : Color.secondary.opacity(0.15),
                    in: Capsule()
                )
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }

    private func copy(_ snippet: Snippet) {
        UIPasteboard.general.string = snippet.content
        store.markUsed(snippet)
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        withAnimation { toast = "Copied “\(snippet.title)”" }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation { toast = nil }
        }
    }
}
