import ScrechKit

@available(iOS 26, macOS 26, visionOS 26, *)
struct ConnectUsageSectionView: View {
    @EnvironmentObject private var store: ValueStore
    @Environment(ConnectUsageVM.self) private var vm

    var body: some View {
        if vm.plan != nil || vm.isLoading || vm.errorMessage != nil || vm.requiresSignIn {
            Section {
                if vm.plan != nil || vm.isLoading || vm.errorMessage != nil {
                    VStack(alignment: .leading) {
                        if let plan = vm.plan {
                            ConnectUsageCardView(plan: plan)
                        } else if vm.isLoading {
                            HStack {
                                Text("Quota")

                                Spacer()

                                ProgressView()
                            }
                        }

                        if let errorMessage = vm.errorMessage {
                            Text(errorMessage)
                                .footnote()
                                .foregroundStyle(.red)
                        }
                    }
                }

                if vm.requiresSignIn, let accountID = store.connectAccount?.id {
                    ConnectWebSignInButton(accountID: accountID, title: "Sign in to refresh quota")
                }
            }
        }
    }
}
