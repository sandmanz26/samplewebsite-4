import SwiftUI

/// Sheet for creating or editing one snippet.
struct SnippetEditorView: View {
    /// `nil` when creating a new snippet.
    let snippet: Snippet?
    let onSave: (Snippet) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var content: String
    @State private var tagText: String
    @FocusState private var contentFocused: Bool

    init(snippet: Snippet?, onSave: @escaping (Snippet) -> Void) {
        self.snippet = snippet
        self.onSave = onSave
        _title = State(initialValue: snippet?.title ?? "")
        _content = State(initialValue: snippet?.content ?? "")
        _tagText = State(initialValue: snippet?.tags.joined(separator: ", ") ?? "")
    }

    private var isValid: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Title") {
                    TextField("Optional — taken from the first line", text: $title)
                }
                Section("Content") {
                    TextEditor(text: $content)
                        .frame(minHeight: 180)
                        .focused($contentFocused)
                }
                Section("Tags") {
                    TextField("Comma separated, e.g. work, email", text: $tagText)
                        .autocorrectionDisabled()
                        .textInputAutocapitalization(.never)
                }
                if let snippet, snippet.useCount > 0 {
                    Section {
                        LabeledContent("Used", value: "\(snippet.useCount)×")
                    }
                }
            }
            .navigationTitle(snippet == nil ? "New Snippet" : "Edit Snippet")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                        .disabled(!isValid)
                        .keyboardShortcut(.return, modifiers: .command)
                }
            }
            .onAppear {
                if snippet == nil { contentFocused = true }
            }
        }
    }

    private func save() {
        var result = snippet ?? Snippet(title: "", content: "")
        result.content = content
        result.title = title.trimmingCharacters(in: .whitespaces).isEmpty
            ? Snippet.makeTitle(from: content)
            : title
        result.tags = tagText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
        onSave(result)
        dismiss()
    }
}
