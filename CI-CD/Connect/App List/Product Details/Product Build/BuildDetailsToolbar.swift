import ScrechKit
import ASC
import OSLog

struct BuildDetailsToolbar: ToolbarContent {
    @Environment(BuildVM.self) private var vm
    @Environment(ActionErrorVM.self) private var actionError
    @Environment(AppVM.self) private var productVM
    @EnvironmentObject private var store: ValueStore

    let build: CiBuildRun

    var body: some ToolbarContent {
        if !store.connectDemoMode, let workflow = build.relationships?.workflow?.data {
            ToolbarItem(placement: .primaryAction) {
                Menu("Build actions", systemImage: "ellipsis") {
                    AsyncButton("Rebuild", systemImage: "hammer.fill") {
                        await rebuild(workflow.id, clean: false)
                    }

                    AsyncButton("Rebuild clean", systemImage: "hammer.fill") {
                        await rebuild(workflow.id, clean: true)
                    }
                }
            }
        }
    }

    private func rebuild(_ workflowID: String, clean: Bool) async {
        let accountID = store.connectAccount?.id

        do {
            let newBuild = try await vm.startRebuild(of: build.id, in: workflowID, clean: clean, store: store)
            guard store.connectAccount?.id == accountID else { return }
            productVM.insertBuild(newBuild)
        } catch {
            Logger().error("Failed to start rebuild: \(error)")
            actionError.present(String(localized: "Could not start build"), message: ConnectAPIError.message(for: error))
        }
    }
}
