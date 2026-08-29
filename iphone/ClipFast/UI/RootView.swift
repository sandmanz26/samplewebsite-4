import SwiftUI

struct RootView: View {
    @EnvironmentObject private var store: ClipboardStore

    var body: some View {
        TabView {
            HistoryView()
                .tabItem { Label("History", systemImage: "clock.arrow.circlepath") }

            SnippetsView()
                .tabItem { Label("Snippets", systemImage: "tray.full") }

            SettingsView()
                .tabItem { Label("Settings", systemImage: "gearshape") }
        }
    }
}
