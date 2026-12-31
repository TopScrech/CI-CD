import ScrechKit

struct CoolifyDeploymentLogsView: View {
    @EnvironmentObject private var store: ValueStore
    
    @State private var vm: CoolifyDeploymentLogsVM
    
    private let deployment: CoolifyDeployment
    
    init(_ deployment: CoolifyDeployment, account: CoolifyAccountSnapshot? = nil) {
        self.deployment = deployment
        _vm = State(initialValue: CoolifyDeploymentLogsVM(fallback: deployment, account: account))
    }
    
    var body: some View {
        ScrollView {
            if vm.isLoading {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if vm.logLines.isEmpty, let errorMessage = vm.errorMessage {
                ContentUnavailableView("Couldn’t load deployments", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
            } else if vm.logLines.isEmpty {
                ContentUnavailableView("No logs available", systemImage: "doc.text.magnifyingglass")
            } else {
                if let errorMessage = vm.errorMessage {
                    Label(errorMessage, systemImage: "exclamationmark.triangle")
                        .footnote()
                        .foregroundStyle(.red)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                
                LazyVStack(alignment: .leading) {
                    ForEach(vm.logLines) { line in
                        HStack(alignment: .top) {
                            Text(line.timeText ?? "--:--")
                                .secondary()
                                .frame(width: 44, alignment: .leading)
                            
                            Text(line.message)
                                .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .footnote(design: .monospaced)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
            }
        }
        .navigationTitle("Deployment logs")
        .navSubtitle(deployment.uuid ?? "")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            if let status = vm.deployment?.status, status.isActive {
                AsyncButton("Cancel deployment", systemImage: "xmark", role: .destructive) {
                    await vm.cancel(store: store)
                }
                .disabled(vm.isCanceling)
            }
        }
        .actionErrorAlert(vm.actionError)
        .liveRefresh(while: vm.deployment?.status.isActive == true && !store.coolifyDemoMode, every: .seconds(5)) {
            await load()
        }
        .task(id: store.coolifyRefreshToken) {
            await load()
        }
        .onChange(of: store.coolifyAccount) {
            store.bumpRefreshToken(for: .coolify)
        }
    }

    private func load() async {
        guard let uuid = deployment.uuid else {
            vm.deployment = deployment
            vm.isLoading = false
            return
        }
        
        await vm.fetchDeployment(uuid, fallback: deployment, store: store)
    }
}

#Preview {
    NavigationStack {
        CoolifyDeploymentLogsView(Preview.coolifyDeployments[0])
    }
    .environmentObject(ValueStore())
}
