import ScrechKit
import ASC
import OSLog

struct AppCardContextMenu: ViewModifier {
    @Environment(AppVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    
    @Binding private var sheetVersions: Bool
    @State private var actionError = ActionErrorVM()
    private let product: CiProduct
    
    init(_ sheetVersions: Binding<Bool>, product: CiProduct) {
        _sheetVersions = sheetVersions
        self.product = product
    }
    
    func body(content: Content) -> some View {
        content
            .contextMenu {
                ForEach(vm.workflows) { workflow in
                    if let name = workflow.attributes?.name {
                        Section {
                            AsyncButton {
                                await startBuild(workflow.id, clean: false)
                            } label: {
                                Text("Start build")
                                Text(name)
                                Image(systemName: "play")
                            }
                            
                            AsyncButton {
                                await startBuild(workflow.id, clean: true)
                            } label: {
                                Text("Start clean build")
                                Text(name)
                                Image(systemName: "play")
                            }
                        }
                    }
                }
                
                if let _ = product.relationships?.app?.data?.id {
                    Section {
                        Button("AltStore Helper", systemImage: "app.dashed") {
                            sheetVersions = true
                        }
                    }
                }
            }
            .actionErrorAlert(actionError)
    }
    
    private func startBuild(_ workflowID: String, clean: Bool) async {
        guard !store.connectDemoMode else { return }
        
        do {
            try await vm.startBuild(workflowID, clean: clean, store: store)
        } catch {
            Logger().error("Failed to start build: \(error)")
            actionError.present(String(localized: "Could not start build"), message: ConnectAPIError.message(for: error))
        }
    }
}

extension View {
    func appCardContextMenu(_ sheetVersions: Binding<Bool>, product: CiProduct) -> some View {
        modifier(AppCardContextMenu(sheetVersions, product: product))
    }
}
