import SwiftUI

@main
struct ClipFastApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var store = ClipboardStore.shared

    var body: some Scene {
        // The app lives in the menu bar; `LSUIElement` keeps it out of the Dock.
        MenuBarExtra("ClipFast", systemImage: "doc.on.clipboard") {
            MenuBarView()
                .environmentObject(store)
        }
        .menuBarExtraStyle(.window)

        Window("Clipboard Manager", id: ManagerWindowID.value) {
            ManagerView()
                .environmentObject(store)
        }
        .defaultSize(width: 900, height: 560)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }

        Settings {
            SettingsView()
        }
    }
}
