import AppKit
import SwiftUI

/// Contents of the menu-bar popover: a live search over recent entries plus the
/// entry points into the manager window and settings.
struct MenuBarView: View {
    @EnvironmentObject private var store: ClipboardStore
    @Environment(\.openWindow) private var openWindow
    @State private var query = ""

    private let visibleLimit = 8

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search clipboard…", text: $query)
                    .textFieldStyle(.plain)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 9)

            Divider()

            ScrollView {
                LazyVStack(spacing: 2) {
                    let items = Array(store.filteredHistory(query: query).prefix(visibleLimit))
                    if items.isEmpty {
                        Text("Copy something and it shows up here.")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                            .padding(.vertical, 24)
                    }
                    ForEach(Array(items.enumerated()), id: \.element.id) { index, item in
                        ClipRowView(item: item, shortcutIndex: index + 1)
                            .onTapGesture { paste(item) }
                            .contextMenu { rowMenu(for: item) }
                    }
                }
                .padding(6)
            }
            .frame(height: 260)

            Divider()

            VStack(spacing: 2) {
                menuButton("Open Quick Paste", systemImage: "bolt.fill", shortcut: Preferences.shared.quickPasteHotkey?.displayString) {
                    QuickPastePanelController.shared.show(mode: .history)
                }
                menuButton("Snippets", systemImage: "tray.full", shortcut: Preferences.shared.snippetsHotkey?.displayString) {
                    QuickPastePanelController.shared.show(mode: .snippets)
                }
                menuButton("Clipboard Manager…", systemImage: "square.grid.2x2") {
                    NSApp.activate()
                    openWindow(id: ManagerWindowID.value)
                }
                menuButton("Settings…", systemImage: "gearshape", shortcut: "⌘,") {
                    NSApp.activate()
                    NSApp.sendAction(Selector(("showSettingsWindow:")), to: nil, from: nil)
                }
                Divider().padding(.vertical, 2)
                menuButton("Quit ClipFast", systemImage: "power", shortcut: "⌘Q") {
                    ClipboardStore.shared.saveNow()
                    NSApp.terminate(nil)
                }
            }
            .padding(6)
        }
        .frame(width: 340)
    }

    @ViewBuilder
    private func rowMenu(for item: ClipItem) -> some View {
        Button("Paste") { paste(item) }
        Button("Copy only") { PasteEngine.copyToPasteboard(item) }
        Button(item.isPinned ? "Unpin" : "Pin") { store.togglePin(item) }
        if item.kind != .image {
            Button("Save as Snippet") {
                let snippet = store.addSnippet(content: item.text)
                Notifier.show(title: "Saved snippet", body: snippet.title)
            }
        }
        Divider()
        Button("Delete", role: .destructive) { store.delete(item) }
    }

    private func paste(_ item: ClipItem) {
        // The popover owns focus while open, so hand the keystroke to whatever
        // was in front before the user clicked the menu bar.
        let target = NSWorkspace.shared.frontmostApplication
        PasteEngine.paste(item, into: target)
    }

    private func menuButton(
        _ title: String,
        systemImage: String,
        shortcut: String? = nil,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack {
                Label(title, systemImage: systemImage)
                Spacer()
                if let shortcut {
                    Text(shortcut)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
    }
}

/// Identifier for the manager `Window` scene.
enum ManagerWindowID {
    static let value = "clipfast.manager"
}
