import ScrechKit

struct CoolifyAppActionButtons: View {
    @Environment(CoolifyAppVM.self) private var vm
    @EnvironmentObject private var store: ValueStore

    let app: CoolifyApp
    var onDeploy: () async -> Void = {}

    var body: some View {
        Section {
            AsyncButton("Deploy", systemImage: "play") {
                await vm.deploy(app.uuid, force: false, store: store)
                await onDeploy()
            }

            AsyncButton {
                await vm.deploy(app.uuid, force: true, store: store)
                await onDeploy()
            } label: {
                Text("Force deploy")
                Text("Without cache")
                Image(systemName: "play")
            }
        }

        Section {
            AsyncButton("Restart", systemImage: "arrow.trianglehead.2.clockwise.rotate.90") {
                await vm.restart(app.uuid, store: store)
                await onDeploy()
            }

            Button("Stop", systemImage: "stop", role: .destructive) {
                vm.isConfirmingStop = true
            }
        }
    }
}
