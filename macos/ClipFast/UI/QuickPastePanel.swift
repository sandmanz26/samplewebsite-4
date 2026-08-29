import AppKit
import Carbon.HIToolbox
import SwiftUI

/// Which list the floating panel is showing.
enum PanelMode: String, CaseIterable, Identifiable {
    case history
    case snippets

    var id: String { rawValue }
    var title: String { self == .history ? "History" : "Snippets" }
    var symbol: String { self == .history ? "clock.arrow.circlepath" : "tray.full" }
}

/// State shared between the panel's SwiftUI body and the AppKit key monitor.
final class QuickPanelModel: ObservableObject {
    @Published var mode: PanelMode = .history
    @Published var query: String = ""
    @Published var selectedIndex: Int = 0

    private let store = ClipboardStore.shared

    var visibleHistory: [ClipItem] { store.filteredHistory(query: query) }
    var visibleSnippets: [Snippet] { store.filteredSnippets(query: query) }

    var rowCount: Int {
        mode == .history ? visibleHistory.count : visibleSnippets.count
    }

    func clampSelection() {
        selectedIndex = max(0, min(selectedIndex, max(0, rowCount - 1)))
    }

    func moveSelection(by delta: Int) {
        guard rowCount > 0 else { return }
        selectedIndex = (selectedIndex + delta + rowCount) % rowCount
    }

    func reset() {
        query = ""
        selectedIndex = 0
    }
}

/// Owns the floating panel: showing it, keyboard handling, and restoring focus
/// to whichever app the user came from.
final class QuickPastePanelController {
    static let shared = QuickPastePanelController()

    let model = QuickPanelModel()

    private var panel: KeyablePanel?
    private var keyMonitor: Any?
    /// The app that was frontmost before the panel opened; ⌘V goes back to it.
    private var previousApp: NSRunningApplication?

    private init() {}

    var isVisible: Bool { panel?.isVisible == true }

    func toggle(mode: PanelMode) {
        if isVisible && model.mode == mode {
            hide()
        } else {
            show(mode: mode)
        }
    }

    func show(mode: PanelMode) {
        previousApp = NSWorkspace.shared.frontmostApplication
        model.mode = mode
        model.reset()

        let panel = self.panel ?? makePanel()
        self.panel = panel
        centerOnActiveScreen(panel)

        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
        installKeyMonitor()
    }

    func hide() {
        removeKeyMonitor()
        panel?.orderOut(nil)
    }

    // MARK: - Actions

    private func activateSelection() {
        let target = previousApp
        switch model.mode {
        case .history:
            let items = model.visibleHistory
            guard model.selectedIndex < items.count else { return }
            let item = items[model.selectedIndex]
            hide()
            PasteEngine.paste(item, into: target)
        case .snippets:
            let snippets = model.visibleSnippets
            guard model.selectedIndex < snippets.count else { return }
            let snippet = snippets[model.selectedIndex]
            ClipboardStore.shared.markUsed(snippet)
            hide()
            PasteEngine.paste(snippet.content, into: target)
        }
    }

    private func selectRow(_ index: Int) {
        guard index < model.rowCount else { return }
        model.selectedIndex = index
        activateSelection()
    }

    private func deleteSelection() {
        switch model.mode {
        case .history:
            let items = model.visibleHistory
            guard model.selectedIndex < items.count else { return }
            ClipboardStore.shared.delete(items[model.selectedIndex])
        case .snippets:
            let snippets = model.visibleSnippets
            guard model.selectedIndex < snippets.count else { return }
            ClipboardStore.shared.delete(snippets[model.selectedIndex])
        }
        model.clampSelection()
    }

    /// Promotes the highlighted history entry into the managed snippet library.
    private func promoteSelectionToSnippet() {
        guard model.mode == .history else { return }
        let items = model.visibleHistory
        guard model.selectedIndex < items.count else { return }
        let item = items[model.selectedIndex]
        guard item.kind != .image else { return }
        let snippet = ClipboardStore.shared.addSnippet(content: item.text)
        Notifier.show(title: "Saved snippet", body: snippet.title)
    }

    private func togglePinOnSelection() {
        guard model.mode == .history else { return }
        let items = model.visibleHistory
        guard model.selectedIndex < items.count else { return }
        ClipboardStore.shared.togglePin(items[model.selectedIndex])
    }

    // MARK: - Keyboard

    private func installKeyMonitor() {
        guard keyMonitor == nil else { return }
        keyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isVisible else { return event }
            return self.handle(event) ? nil : event
        }
    }

    private func removeKeyMonitor() {
        if let keyMonitor { NSEvent.removeMonitor(keyMonitor) }
        keyMonitor = nil
    }

    /// Returns true when the event was consumed.
    private func handle(_ event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        let hasCommand = flags.contains(.command)

        switch Int(event.keyCode) {
        case kVK_Escape:
            hide()
            return true
        case kVK_Return, kVK_ANSI_KeypadEnter:
            activateSelection()
            return true
        case kVK_DownArrow:
            model.moveSelection(by: 1)
            return true
        case kVK_UpArrow:
            model.moveSelection(by: -1)
            return true
        case kVK_Tab:
            model.mode = model.mode == .history ? .snippets : .history
            model.selectedIndex = 0
            return true
        case kVK_Delete where hasCommand:
            deleteSelection()
            return true
        default:
            break
        }

        guard hasCommand, let characters = event.charactersIgnoringModifiers else { return false }

        // ⌘1…⌘9 jump straight to a row — the fastest path for the top results.
        if let digit = Int(characters), (1...9).contains(digit) {
            selectRow(digit - 1)
            return true
        }

        switch characters.lowercased() {
        case "p":
            togglePinOnSelection()
            return true
        case "d":
            promoteSelectionToSnippet()
            return true
        default:
            return false
        }
    }

    // MARK: - Window plumbing

    private func makePanel() -> KeyablePanel {
        let panel = KeyablePanel(
            contentRect: NSRect(x: 0, y: 0, width: 560, height: 420),
            styleMask: [.titled, .fullSizeContentView, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.level = .floating
        panel.hidesOnDeactivate = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.contentView = NSHostingView(
            rootView: QuickPanelView(model: model)
                .environmentObject(ClipboardStore.shared)
        )
        panel.onResignKey = { [weak self] in self?.hide() }
        return panel
    }

    private func centerOnActiveScreen(_ panel: NSPanel) {
        let mouse = NSEvent.mouseLocation
        let screen = NSScreen.screens.first { NSMouseInRect(mouse, $0.frame, false) } ?? NSScreen.main
        guard let frame = screen?.visibleFrame else { return }
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(
            x: frame.midX - size.width / 2,
            y: frame.midY - size.height / 2 + frame.height * 0.1
        ))
    }
}

/// `NSPanel` refuses key status by default when borderless/non-activating.
final class KeyablePanel: NSPanel {
    var onResignKey: (() -> Void)?

    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { true }

    override func resignKey() {
        super.resignKey()
        onResignKey?()
    }
}

// MARK: - Panel body

private struct QuickPanelView: View {
    @ObservedObject var model: QuickPanelModel
    @EnvironmentObject private var store: ClipboardStore
    @FocusState private var searchFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            list
            Divider()
            footer
        }
        .frame(width: 560, height: 420)
        .background(.regularMaterial)
        .onAppear { searchFocused = true }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search \(model.mode.title.lowercased())…", text: $model.query)
                .textFieldStyle(.plain)
                .font(.system(size: 15))
                .focused($searchFocused)
                .onChange(of: model.query) { _, _ in model.selectedIndex = 0 }

            Picker("", selection: $model.mode) {
                ForEach(PanelMode.allCases) { mode in
                    Label(mode.title, systemImage: mode.symbol).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .frame(width: 190)
            .onChange(of: model.mode) { _, _ in model.selectedIndex = 0 }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder
    private var list: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 2) {
                    switch model.mode {
                    case .history:
                        ForEach(Array(model.visibleHistory.enumerated()), id: \.element.id) { index, item in
                            ClipRowView(
                                item: item,
                                shortcutIndex: index + 1,
                                isSelected: index == model.selectedIndex
                            )
                            .id(index)
                            .onTapGesture { model.selectedIndex = index }
                        }
                    case .snippets:
                        ForEach(Array(model.visibleSnippets.enumerated()), id: \.element.id) { index, snippet in
                            SnippetRowView(
                                snippet: snippet,
                                shortcutIndex: index + 1,
                                isSelected: index == model.selectedIndex
                            )
                            .id(index)
                            .onTapGesture { model.selectedIndex = index }
                        }
                    }

                    if model.rowCount == 0 {
                        Text(model.query.isEmpty ? "Nothing here yet." : "No matches for “\(model.query)”.")
                            .foregroundStyle(.secondary)
                            .padding(.top, 40)
                    }
                }
                .padding(6)
            }
            .onChange(of: model.selectedIndex) { _, index in
                withAnimation(.easeOut(duration: 0.12)) { proxy.scrollTo(index, anchor: .center) }
            }
        }
    }

    private var footer: some View {
        HStack(spacing: 14) {
            hint("↩", "Paste")
            hint("⌘1-9", "Quick pick")
            hint("⌘P", "Pin")
            hint("⌘D", "Save snippet")
            hint("⌘⌫", "Delete")
            Spacer()
            hint("⇥", "Switch list")
        }
        .font(.system(size: 10))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 7)
    }

    private func hint(_ key: String, _ label: String) -> some View {
        HStack(spacing: 3) {
            Text(key).monospaced().fontWeight(.medium)
            Text(label)
        }
    }
}

/// Snippet counterpart of `ClipRowView`.
struct SnippetRowView: View {
    let snippet: Snippet
    var shortcutIndex: Int?
    var isSelected: Bool = false

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "text.badge.star")
                .frame(width: 28, height: 28)
                .foregroundStyle(isSelected ? Color.white : Color.accentColor)

            VStack(alignment: .leading, spacing: 1) {
                Text(snippet.title)
                    .lineLimit(1)
                    .font(.system(size: 13, weight: .medium))
                Text(snippet.content.replacingOccurrences(of: "\n", with: " "))
                    .lineLimit(1)
                    .font(.system(size: 10))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
            }

            Spacer(minLength: 4)

            if !snippet.tags.isEmpty {
                Text(snippet.tags.joined(separator: ", "))
                    .font(.system(size: 10))
                    .foregroundStyle(isSelected ? Color.white.opacity(0.8) : Color.secondary)
            }

            if let shortcutIndex, shortcutIndex <= 9 {
                Text("\(shortcutIndex)")
                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                    .padding(.horizontal, 5)
                    .padding(.vertical, 1)
                    .background(
                        RoundedRectangle(cornerRadius: 3)
                            .fill(isSelected ? Color.white.opacity(0.25) : Color.secondary.opacity(0.15))
                    )
                    .foregroundStyle(isSelected ? Color.white : Color.secondary)
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .contentShape(Rectangle())
    }
}
