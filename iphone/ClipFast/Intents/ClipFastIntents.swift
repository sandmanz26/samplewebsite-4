import AppIntents
import UIKit

/// Copy a saved snippet onto the clipboard without opening the app.
///
/// Assign it a Back Tap, an Action Button, a Home Screen icon or a Siri phrase
/// and a snippet is one gesture away.
struct CopySnippetIntent: AppIntent {
    static var title: LocalizedStringResource = "Copy Snippet"
    static var description = IntentDescription("Puts a saved ClipFast snippet on the clipboard.")
    static var openAppWhenRun = false

    @Parameter(title: "Snippet")
    var snippet: SnippetEntity

    static var parameterSummary: some ParameterSummary {
        Summary("Copy \(\.$snippet) to the clipboard")
    }

    @MainActor
    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        UIPasteboard.general.string = snippet.content
        return .result(
            value: snippet.content,
            dialog: IntentDialog("Copied “\(snippet.title)”")
        )
    }
}

/// Save arbitrary text as a snippet. Handy as the tail of a longer shortcut.
struct SaveToClipFastIntent: AppIntent {
    static var title: LocalizedStringResource = "Save to ClipFast"
    static var description = IntentDescription("Saves text as a ClipFast snippet.")
    static var openAppWhenRun = false

    @Parameter(title: "Text")
    var text: String

    @Parameter(title: "Title")
    var name: String?

    static var parameterSummary: some ParameterSummary {
        Summary("Save \(\.$text) to ClipFast") {
            \.$name
        }
    }

    func perform() async throws -> some IntentResult & ProvidesDialog {
        let title = name?.isEmpty == false ? name! : Snippet.makeTitle(from: text)
        let snippet = Snippet(title: title, content: text)
        ClipboardStore.appendFromExtension(item: nil, snippet: snippet)
        return .result(dialog: IntentDialog("Saved “\(snippet.title)”"))
    }
}

/// Save whatever is on the clipboard right now.
struct SaveClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Save Clipboard to ClipFast"
    static var description = IntentDescription("Files the current clipboard contents in ClipFast.")
    static var openAppWhenRun = false

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard let text = UIPasteboard.general.string, !text.isEmpty else {
            return .result(dialog: IntentDialog("There is no text on the clipboard."))
        }
        ClipboardStore.appendFromExtension(
            item: ClipItem.make(from: text, source: "Shortcut"),
            snippet: nil
        )
        return .result(dialog: IntentDialog("Saved to ClipFast."))
    }
}

/// Registers the intents above as ready-made shortcuts, so they show up in the
/// Shortcuts app gallery and respond to Siri without any set-up.
struct ClipFastShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: CopySnippetIntent(),
            phrases: [
                "Copy a snippet from \(.applicationName)",
                "\(.applicationName) copy snippet"
            ],
            shortTitle: "Copy Snippet",
            systemImageName: "doc.on.clipboard"
        )
        AppShortcut(
            intent: SaveClipboardIntent(),
            phrases: [
                "Save my clipboard to \(.applicationName)",
                "\(.applicationName) save clipboard"
            ],
            shortTitle: "Save Clipboard",
            systemImageName: "tray.and.arrow.down"
        )
    }
}
