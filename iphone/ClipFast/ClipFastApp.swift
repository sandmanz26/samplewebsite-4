import SwiftUI

@main
struct ClipFastApp: App {
    @StateObject private var store = ClipboardStore.shared
    @Environment(\.scenePhase) private var scenePhase

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
        }
        .onChange(of: scenePhase) { _, phase in
            // The share extension writes from another process, so flush our own
            // pending changes before going away and re-read on the way back.
            switch phase {
            case .background, .inactive:
                store.saveNow()
            case .active:
                store.reload()
            @unknown default:
                break
            }
        }
    }
}
