import ScrechKit
import ASC

struct ConnectAppList: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var vm = AppListVM()
    @EnvironmentObject private var store: ValueStore
    
    @State private var sheetAuth = false
    
    var body: some View {
        // The cache only speeds up loading, so it is hidden after a failure, but open app screens still need it
        let products = vm.errorMessage == nil
            ? vm.visibleProducts(hidingRemovedApps: store.connectHideRemovedApps && !store.connectDemoMode)
            : []

        List {
            if store.connectDemoMode || store.connectAuthorized {
                if let errorMessage = vm.errorMessage {
                    ProjectListErrorView(message: errorMessage) {
                        store.bumpRefreshToken(for: .connect)
                    } openSettings: {
                        sheetAuth = true
                    }
                }
                
                Section {
                    ForEach(products) {
                        AppCard($0)
                            .environment(vm.appViewModel(for: $0.id))
                    }
                }
            } else {
                ProjectListCredentialsUnavailableView(serviceName: "App Store Connect") {
                    sheetAuth = true
                }
            }
        }
        .navigationDestination(for: ProductRoute.self) { route in
            if let product = vm.products.first(where: { $0.id == route.id }) {
                ProductDetails(product)
                    .environment(vm.appViewModel(for: route.id))
            }
        }
        .animation(reduceMotion ? nil : .default, value: products.map(\.id))
        .scrollIndicators(.never)
        .task {
            fetch()
        }
        .refreshable {
            await Task { await loadProducts() }.value
        }
        .sheet($sheetAuth) {
            NavigationStack {
                ConnectAuthView {
                    fetch()
                }
            }
        }
        .onChange(of: store.connectAccount?.id, fetch)
        .onChange(of: store.connectDemoMode, fetch)
        .onChange(of: store.connectRefreshToken, fetch)
    }
    
    private func fetch() {
        Task { await loadProducts() }
    }

    private func loadProducts() async {
        await vm.fetchProducts(store: store)
    }
}

#Preview {
    ConnectAppList()
        .darkSchemePreferred()
        .environmentObject(ValueStore())
}
