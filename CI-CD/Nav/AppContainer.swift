import SwiftUI
import SwiftData

struct AppContainer: View {
    @StateObject private var store = ValueStore()
    @Environment(\.modelContext) private var modelContext
    @Environment(\.scenePhase) private var scenePhase
    
    var body: some View {
#if os(visionOS)
        HomeView()
            .environmentObject(store)
#if canImport(Appearance)
            .preferredColorScheme(store.appearance.scheme)
#endif
            .task(id: modelContext) {
                store.configure(context: modelContext)
            }
            .onChange(of: scenePhase) {
                refreshAccounts()
            }
#else
        NavigationStack {
            HomeView()
        }
#if os(iOS)
        .statusBarHidden(!store.showStatusBar)
#endif
        .environmentObject(store)
#if canImport(Appearance)
        .preferredColorScheme(store.appearance.scheme)
#endif
        .task(id: modelContext) {
            store.configure(context: modelContext)
        }
        .onChange(of: scenePhase) {
            refreshAccounts()
        }
#endif
    }
    
    /// Picks up secrets that iCloud Keychain synced while the app was in the background
    private func refreshAccounts() {
        guard scenePhase == .active else { return }
        store.refreshSelections()
    }
}

#Preview {
    AppContainer()
        .darkSchemePreferred()
        .modelContainer(PreviewModelContainer.inMemory)
}
