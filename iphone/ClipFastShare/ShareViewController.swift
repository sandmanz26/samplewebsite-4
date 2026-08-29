import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// The "Add to ClipFast" entry in the iOS share sheet.
///
/// iOS has no third-party right-click menu; the share sheet is the system-wide
/// contextual action surface, and it is reachable from the text-selection menu
/// in every app. Selecting text ▸ Share ▸ ClipFast lands here.
final class ShareViewController: UIViewController {

    override func viewDidLoad() {
        super.viewDidLoad()
        loadSharedText { [weak self] text in
            guard let self else { return }
            guard let text, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                self.finish()
                return
            }
            self.present(text: text)
        }
    }

    // MARK: - Input

    /// Prefer plain text; fall back to a URL, then to anything text-like.
    private static let acceptedTypes = [
        UTType.plainText.identifier,
        UTType.url.identifier,
        UTType.text.identifier
    ]

    /// Pulls plain text or a URL out of the extension context.
    private func loadSharedText(completion: @escaping (String?) -> Void) {
        let items = (extensionContext?.inputItems as? [NSExtensionItem]) ?? []
        let providers = items.flatMap { $0.attachments ?? [] }
        loadText(from: providers, typeIndex: 0, completion: completion)
    }

    /// Walks `acceptedTypes` in order until one of the providers yields text.
    private func loadText(
        from providers: [NSItemProvider],
        typeIndex: Int,
        completion: @escaping (String?) -> Void
    ) {
        guard typeIndex < Self.acceptedTypes.count else {
            DispatchQueue.main.async { completion(nil) }
            return
        }
        let identifier = Self.acceptedTypes[typeIndex]
        guard let provider = providers.first(where: {
            $0.hasItemConformingToTypeIdentifier(identifier)
        }) else {
            loadText(from: providers, typeIndex: typeIndex + 1, completion: completion)
            return
        }

        provider.loadItem(forTypeIdentifier: identifier, options: nil) { [weak self] value, _ in
            let text: String?
            switch value {
            case let string as String: text = string
            case let url as URL: text = url.absoluteString
            case let data as Data: text = String(data: data, encoding: .utf8)
            case let attributed as NSAttributedString: text = attributed.string
            default: text = nil
            }
            DispatchQueue.main.async {
                if let text {
                    completion(text)
                } else {
                    self?.loadText(from: providers, typeIndex: typeIndex + 1, completion: completion)
                }
            }
        }
    }

    // MARK: - UI

    private func present(text: String) {
        let view = ShareFormView(
            text: text,
            onSave: { [weak self] destination, title, tags in
                self?.save(text: text, destination: destination, title: title, tags: tags)
            },
            onCancel: { [weak self] in self?.finish() }
        )
        let hosting = UIHostingController(rootView: view)
        addChild(hosting)
        hosting.view.frame = self.view.bounds
        hosting.view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        self.view.addSubview(hosting.view)
        hosting.didMove(toParent: self)
    }

    // MARK: - Output

    private func save(text: String, destination: ShareDestination, title: String, tags: [String]) {
        switch destination {
        case .history:
            ClipboardStore.appendFromExtension(
                item: ClipItem.make(from: text, source: "Shared"),
                snippet: nil
            )
        case .snippet:
            let resolved = title.trimmingCharacters(in: .whitespaces).isEmpty
                ? Snippet.makeTitle(from: text)
                : title
            ClipboardStore.appendFromExtension(
                item: nil,
                snippet: Snippet(title: resolved, content: text, tags: tags)
            )
        }
        finish()
    }

    private func finish() {
        extensionContext?.completeRequest(returningItems: nil)
    }
}

enum ShareDestination: String, CaseIterable, Identifiable {
    case history
    case snippet

    var id: String { rawValue }
    var label: String { self == .history ? "History" : "Snippet" }
}

/// The little form the share sheet shows before saving.
private struct ShareFormView: View {
    let text: String
    let onSave: (ShareDestination, String, [String]) -> Void
    let onCancel: () -> Void

    @State private var destination: ShareDestination = .history
    @State private var title = ""
    @State private var tagText = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Save to") {
                    Picker("Destination", selection: $destination) {
                        ForEach(ShareDestination.allCases) { option in
                            Text(option.label).tag(option)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                }

                if destination == .snippet {
                    Section("Title") {
                        TextField(Snippet.makeTitle(from: text), text: $title)
                    }
                    Section("Tags") {
                        TextField("Comma separated", text: $tagText)
                            .autocorrectionDisabled()
                            .textInputAutocapitalization(.never)
                    }
                }

                Section("Text") {
                    Text(text)
                        .font(.callout)
                        .lineLimit(8)
                }
            }
            .navigationTitle("Add to ClipFast")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", action: onCancel)
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        let tags = tagText
                            .split(separator: ",")
                            .map { $0.trimmingCharacters(in: .whitespaces) }
                            .filter { !$0.isEmpty }
                        onSave(destination, title, tags)
                    }
                }
            }
        }
    }
}
