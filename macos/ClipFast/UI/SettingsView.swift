import AppKit
import SwiftUI

struct SettingsView: View {
    var body: some View {
        TabView {
            GeneralSettingsTab()
                .tabItem { Label("General", systemImage: "gearshape") }
            ShortcutSettingsTab()
                .tabItem { Label("Shortcuts", systemImage: "command") }
            IntegrationSettingsTab()
                .tabItem { Label("Integration", systemImage: "square.and.arrow.down.on.square") }
        }
        .frame(width: 480)
    }
}

private struct GeneralSettingsTab: View {
    @ObservedObject private var prefs = Preferences.shared

    var body: some View {
        Form {
            Toggle("Watch the clipboard", isOn: $prefs.monitorEnabled)
            Toggle("Paste automatically after picking an entry", isOn: $prefs.pasteAutomatically)
            Toggle("Launch ClipFast at login", isOn: $prefs.launchAtLogin)

            Picker("Keep", selection: $prefs.historyLimit) {
                Text("50 entries").tag(50)
                Text("100 entries").tag(100)
                Text("200 entries").tag(200)
                Text("500 entries").tag(500)
                Text("1000 entries").tag(1000)
            }
            Text("Pinned entries are kept regardless of this limit.")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider()

            LabeledContent("Storage") {
                Button("Reveal data folder") {
                    NSWorkspace.shared.activateFileViewerSelecting([Persistence.historyURL])
                }
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 8)
    }
}

private struct ShortcutSettingsTab: View {
    @ObservedObject private var prefs = Preferences.shared

    var body: some View {
        Form {
            Section {
                ShortcutRecorder(title: "Quick paste panel", combo: $prefs.quickPasteHotkey)
                ShortcutRecorder(title: "Snippets panel", combo: $prefs.snippetsHotkey)
                ShortcutRecorder(title: "Save selection as snippet", combo: $prefs.captureSelectionHotkey)
            } footer: {
                Text("Click a shortcut, press the new combination, or press ⎋ to cancel.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Inside the panel") {
                shortcutRow("↩", "Paste the highlighted entry")
                shortcutRow("⌘1 – ⌘9", "Paste that row straight away")
                shortcutRow("↑ ↓", "Move the highlight")
                shortcutRow("⇥", "Switch between History and Snippets")
                shortcutRow("⌘P", "Pin or unpin")
                shortcutRow("⌘D", "Save the entry as a snippet")
                shortcutRow("⌘⌫", "Delete the entry")
                shortcutRow("⎋", "Close the panel")
            }
        }
        .formStyle(.grouped)
        // Re-register with the system whenever a combination changes.
        .onChange(of: prefs.quickPasteHotkey) { _, _ in HotkeyManager.shared.reloadFromPreferences() }
        .onChange(of: prefs.snippetsHotkey) { _, _ in HotkeyManager.shared.reloadFromPreferences() }
        .onChange(of: prefs.captureSelectionHotkey) { _, _ in HotkeyManager.shared.reloadFromPreferences() }
        .padding(.vertical, 8)
    }

    private func shortcutRow(_ keys: String, _ description: String) -> some View {
        HStack {
            Text(keys)
                .monospaced()
                .frame(width: 90, alignment: .leading)
            Text(description)
                .foregroundStyle(.secondary)
            Spacer()
        }
        .font(.caption)
    }
}

private struct IntegrationSettingsTab: View {
    @ObservedObject private var prefs = Preferences.shared
    @State private var accessibilityGranted = false
    @State private var newIgnoredBundleID = ""

    var body: some View {
        Form {
            Section("Accessibility") {
                LabeledContent("Automatic paste") {
                    HStack(spacing: 8) {
                        Image(systemName: accessibilityGranted ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                            .foregroundStyle(accessibilityGranted ? .green : .orange)
                        Text(accessibilityGranted ? "Allowed" : "Not allowed")
                        if !accessibilityGranted {
                            Button("Grant…") {
                                PasteEngine.requestAccessibilityPermission()
                            }
                        }
                    }
                }
                Text("ClipFast needs Accessibility permission to press ⌘V for you. Without it, entries are still copied — you just paste them yourself.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Section("Right-click menu") {
                Text("ClipFast installs three system Services. Select text in any app, right-click, and open the Services submenu:")
                    .font(.caption)
                serviceRow("Add to ClipFast", "Files the selection in the history")
                serviceRow("Save as ClipFast Snippet", "Adds it to the snippet library")
                serviceRow("Paste Latest from ClipFast", "Replaces the selection with the newest entry")
                Text("If they do not appear, turn them on in System Settings ▸ Keyboard ▸ Keyboard Shortcuts ▸ Services ▸ Text.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Open Keyboard Shortcuts settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.preference.keyboard?Shortcuts") {
                        NSWorkspace.shared.open(url)
                    }
                }
            }

            Section("Never record from") {
                ForEach(prefs.ignoredBundleIDs, id: \.self) { bundleID in
                    HStack {
                        Text(bundleID).font(.system(size: 11, design: .monospaced))
                        Spacer()
                        Button {
                            prefs.ignoredBundleIDs.removeAll { $0 == bundleID }
                        } label: {
                            Image(systemName: "minus.circle")
                        }
                        .buttonStyle(.borderless)
                    }
                }
                HStack {
                    TextField("com.example.app", text: $newIgnoredBundleID)
                    Button("Add") {
                        let trimmed = newIgnoredBundleID.trimmingCharacters(in: .whitespaces)
                        guard !trimmed.isEmpty, !prefs.ignoredBundleIDs.contains(trimmed) else { return }
                        prefs.ignoredBundleIDs.append(trimmed)
                        newIgnoredBundleID = ""
                    }
                }
                Text("Copies made while one of these apps is frontmost are ignored. Payloads marked concealed by password managers are always skipped.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
        .padding(.vertical, 8)
        .onAppear { accessibilityGranted = PasteEngine.isTrustedForAccessibility }
    }

    private func serviceRow(_ name: String, _ detail: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            Image(systemName: "arrowtriangle.right.fill").font(.system(size: 8))
            Text(name).fontWeight(.medium)
            Text(detail).foregroundStyle(.secondary)
            Spacer()
        }
        .font(.caption)
    }
}
