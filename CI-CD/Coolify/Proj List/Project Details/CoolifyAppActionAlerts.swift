import ScrechKit

struct CoolifyAppActionAlerts: ViewModifier {
    @Environment(CoolifyAppVM.self) private var vm
    @EnvironmentObject private var store: ValueStore

    let app: CoolifyApp

    func body(content: Content) -> some View {
        @Bindable var vm = vm

        return content
            .alert("Stop \(app.name)?", isPresented: $vm.isConfirmingStop) {
                Button("Cancel", role: .cancel) {}

                AsyncButton("Stop", role: .destructive) {
                    await vm.stop(app.uuid, store: store)
                }
            } message: {
                Text("The app will be unavailable until you deploy or restart it")
            }
            .actionErrorAlert(vm.actionError)
    }
}

extension View {
    func coolifyAppActionAlerts(_ app: CoolifyApp) -> some View {
        modifier(CoolifyAppActionAlerts(app: app))
    }
}
