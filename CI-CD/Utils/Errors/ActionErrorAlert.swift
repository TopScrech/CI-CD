import SwiftUI

struct ActionErrorAlert: ViewModifier {
    @Environment(ActionErrorVM.self) private var vm

    func body(content: Content) -> some View {
        @Bindable var vm = vm

        return content
            .alert(vm.title, isPresented: $vm.isPresented) {
                Button("OK", role: .cancel) {}
            } message: {
                Text(vm.message)
            }
    }
}

extension View {
    func actionErrorAlert(_ vm: ActionErrorVM) -> some View {
        modifier(ActionErrorAlert())
            .environment(vm)
    }
}
