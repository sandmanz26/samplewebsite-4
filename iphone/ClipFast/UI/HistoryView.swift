import SwiftUI
import UIKit

/// The clipboard history tab.
struct HistoryView: View {
    @EnvironmentObject private var store: ClipboardStore
    @ObservedObject private var prefs = Preferences.shared
    @Environment(\.scenePhase) private var scenePhase

    @State private var query = ""
    @State private var toast: String?
    @State private var showClearConfirmation = false
    /// Set when the app comes forward and there is text waiting to be filed.
    @State private var offerClipboardCapture = false

    private var items: [ClipItem] { store.filteredHistory(query: query) }

    var body: some View {
        NavigationStack {
            List {
                if offerClipboardCapture {
                    Section {
                        captureBanner
                    }
                }

                if items.isEmpty {
                    ContentUnavailableView(
                        query.isEmpty ? "Nothing saved yet" : "No matches",
                        systemImage: "doc.on.clipboard",
                        description: Text(
                            query.isEmpty
                                ? "Use the Paste button above, or share text into ClipFast from any app."
                                : "Nothing here matches “\(query)”."
                        )
                    )
                    .listRowSeparator(.hidden)
                } else {
                    ForEach(items) { item in
                        Button {
                            copy(item)
                        } label: {
                            ClipRowView(item: item)
                        }
                        .buttonStyle(.plain)
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                store.delete(item)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                        .swipeActions(edge: .leading) {
                            Button {
                                store.togglePin(item)
                            } label: {
                                Label(item.isPinned ? "Unpin" : "Pin", systemImage: "pin")
                            }
                            .tint(.orange)

                            if item.kind != .image {
                                Button {
                                    let snippet = store.addSnippet(content: item.text)
                                    show("Saved “\(snippet.title)”")
                                } label: {
                                    Label("Snippet", systemImage: "tray.and.arrow.down")
                                }
                                .tint(.accentColor)
                            }
                        }
                        .contextMenu {
                            Button {
                                copy(item)
                            } label: {
                                Label("Copy", systemImage: "doc.on.doc")
                            }
                            if item.kind != .image {
                                Button {
                                    let snippet = store.addSnippet(content: item.text)
                                    show("Saved “\(snippet.title)”")
                                } label: {
                                    Label("Save as Snippet", systemImage: "tray.and.arrow.down")
                                }
                                ShareLink(item: item.text)
                            }
                            Button(role: .destructive) {
                                store.delete(item)
                            } label: {
                                Label("Delete", systemImage: "trash")
                            }
                        }
                    }
                }
            }
            .listStyle(.plain)
            .navigationTitle("History")
            .searchable(text: $query, prompt: "Search history")
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        showClearConfirmation = true
                    } label: {
                        Image(systemName: "trash")
                    }
                    .disabled(store.history.allSatisfy(\.isPinned))
                }
                ToolbarItem(placement: .topBarTrailing) {
                    // PasteButton reads the clipboard without raising the
                    // system paste prompt, which a manual read would.
                    PasteButton(payloadType: String.self) { strings in
                        guard let text = strings.first else { return }
                        capture(text)
                    }
                    .labelStyle(.iconOnly)
                    .buttonBorderShape(.capsule)
                }
            }
            .confirmationDialog(
                "Clear the history?",
                isPresented: $showClearConfirmation,
                titleVisibility: .visible
            ) {
                Button("Clear unpinned entries", role: .destructive) {
                    store.clearHistory(keepingPinned: true)
                }
            } message: {
                Text("Pinned entries and snippets are kept.")
            }
            .overlay(alignment: .bottom) {
                if let toast {
                    ToastView(message: toast)
                        .padding(.bottom, 12)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active else { return }
            // Another process (the share extension) may have written while we
            // were suspended.
            store.reload()
            offerClipboardCapture = prefs.captureOnLaunch && UIPasteboard.general.hasStrings
        }
    }

    private var captureBanner: some View {
        HStack {
            Image(systemName: "doc.on.clipboard")
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 1) {
                Text("Something is on your clipboard")
                    .font(.callout.weight(.medium))
                Text("Save it to ClipFast?")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            PasteButton(payloadType: String.self) { strings in
                guard let text = strings.first else { return }
                capture(text)
                offerClipboardCapture = false
            }
            .buttonBorderShape(.capsule)
            .labelStyle(.titleOnly)

            Button {
                offerClipboardCapture = false
            } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.borderless)
            .foregroundStyle(.secondary)
        }
    }

    private func capture(_ text: String) {
        guard !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        store.record(ClipItem.make(from: text, source: "Clipboard"))
        show("Saved to history")
    }

    private func copy(_ item: ClipItem) {
        switch item.kind {
        case .image:
            if let data = item.imageData, let image = UIImage(data: data) {
                UIPasteboard.general.image = image
            }
        case .text, .url:
            UIPasteboard.general.string = item.text
        }
        UIImpactFeedbackGenerator(style: .light).impactOccurred()
        show("Copied")
    }

    private func show(_ message: String) {
        withAnimation { toast = message }
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
            withAnimation { toast = nil }
        }
    }
}

/// Small transient confirmation shown above the tab bar.
struct ToastView: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.footnote.weight(.medium))
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .background(.thinMaterial, in: Capsule())
            .overlay(Capsule().strokeBorder(.separator))
            .shadow(radius: 6, y: 2)
    }
}
