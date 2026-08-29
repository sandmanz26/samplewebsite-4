import SwiftUI
import UIKit

struct SettingsView: View {
    @EnvironmentObject private var store: ClipboardStore
    @ObservedObject private var prefs = Preferences.shared

    var body: some View {
        NavigationStack {
            Form {
                Section("History") {
                    Picker("Keep", selection: $prefs.historyLimit) {
                        Text("50 entries").tag(50)
                        Text("100 entries").tag(100)
                        Text("200 entries").tag(200)
                        Text("500 entries").tag(500)
                        Text("1000 entries").tag(1000)
                    }
                    Toggle("Offer to save the clipboard on launch", isOn: $prefs.captureOnLaunch)
                } footer: {
                    Text("Pinned entries are kept regardless of the limit. iOS never gives a background app access to the clipboard, so ClipFast can only check whether text is waiting — it reads nothing until you tap Paste.")
                }

                Section("Getting text in") {
                    row(
                        "square.and.arrow.up",
                        "Share sheet",
                        "Select text anywhere, tap Share, and choose ClipFast."
                    )
                    row(
                        "doc.on.clipboard",
                        "Paste button",
                        "The button on the History tab files whatever is on the clipboard."
                    )
                    row(
                        "app.badge.checkmark",
                        "Shortcuts and Siri",
                        "“Copy Snippet” and “Save Clipboard to ClipFast” work as Back Tap, Action Button or Siri phrases."
                    )
                }

                Section("Keyboard") {
                    LabeledContent("New snippet", value: "⌘N")
                    LabeledContent("Save the open snippet", value: "⌘↩")
                }

                Section("Storage") {
                    LabeledContent("History", value: "\(store.history.count) entries")
                    LabeledContent("Snippets", value: "\(store.snippets.count)")
                    LabeledContent("Shared with extension") {
                        Label(
                            AppGroup.isAvailable ? "Yes" : "Local only",
                            systemImage: AppGroup.isAvailable ? "checkmark.circle.fill" : "exclamationmark.circle"
                        )
                        .foregroundStyle(AppGroup.isAvailable ? .green : .orange)
                    }
                } footer: {
                    if !AppGroup.isAvailable {
                        Text("Turn on the App Groups capability (\(AppGroup.identifier)) for both targets in Xcode so the share extension writes into the same library. Until then the app stores everything in its own container and the extension's saves stay separate.")
                    } else {
                        Text("Stored as JSON in the shared container, readable by the share extension and the Shortcuts intents.")
                    }
                }

                Section {
                    Button("Open iOS Settings") {
                        if let url = URL(string: UIApplication.openSettingsURLString) {
                            UIApplication.shared.open(url)
                        }
                    }
                }
            }
            .navigationTitle("Settings")
        }
    }

    private func row(_ symbol: String, _ title: String, _ detail: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: symbol)
                .frame(width: 24)
                .foregroundStyle(Color.accentColor)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout.weight(.medium))
                Text(detail).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}
