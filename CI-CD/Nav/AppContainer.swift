import SwiftUI
import SwiftData

struct AppContainer: View {
    @StateObject private var store = ValueStore()
    @State private var usageVM = ConnectUsageVM()
    @Environment(\.modelContext) private var modelContext
    
    var body: some View {
#if os(visionOS)
        HomeView()
            .environmentObject(store)
            .environment(usageVM)
#if canImport(Appearance)
            .preferredColorScheme(store.appearance.scheme)
#endif
            .task(id: modelContext) {
                store.configure(context: modelContext)
            }
            .task(id: "\(store.connectAccount?.id.uuidString ?? "").\(store.connectDemoMode).\(store.connectRefreshToken)") {
                usageVM.refresh(account: store.connectAccount, restart: true)
            }
#else
        NavigationStack {
            HomeView()
        }
#if os(iOS)
        .statusBarHidden(!store.showStatusBar)
#endif
        .environmentObject(store)
        .environment(usageVM)
#if canImport(Appearance)
        .preferredColorScheme(store.appearance.scheme)
#endif
        .task(id: modelContext) {
            store.configure(context: modelContext)
        }
        .task(id: "\(store.connectAccount?.id.uuidString ?? "").\(store.connectDemoMode).\(store.connectRefreshToken)") {
            usageVM.refresh(account: store.connectAccount, restart: true)
        }
#endif
    }
}

#Preview {
    AppContainer()
        .darkSchemePreferred()
        .modelContainer(PreviewModelContainer.inMemory)
}
