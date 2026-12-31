import ScrechKit

struct CoolifyDeploymentList: View {
    @Environment(CoolifyAppDetailsVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    
    let appUUID: String
    
    var body: some View {
        if let error = vm.deploymentsError {
            VStack(alignment: .leading) {
                Text("Couldn’t load deployments")
                    .headline()
                
                Text(error)
                    .subheadline()
                    .secondary()
            }
            
            AsyncButton("Retry", systemImage: "arrow.clockwise") {
                await vm.fetchDeployments(appUUID, store: store)
            }
        }
        
        if vm.isLoading {
            ProgressView()
                .frame(maxWidth: .infinity, alignment: .center)
        } else if vm.deployments.isEmpty {
            if vm.deploymentsError == nil {
                ContentUnavailableView("No deployments yet", systemImage: "shippingbox")
            }
        } else {
            ForEach(vm.deployments) { deployment in
                NavigationLink {
                    CoolifyDeploymentLogsView(deployment, account: store.coolifyAccount)
                } label: {
                    CoolifyDeploymentCard(deployment)
                }
                .contextMenu {
                    if deployment.status.isActive {
                        AsyncButton("Cancel deployment", systemImage: "xmark", role: .destructive) {
                            await vm.cancelDeployment(deployment, appUUID: appUUID, store: store)
                        }
                    }
                }
                .swipeActions {
                    if deployment.status.isActive {
                        AsyncButton("Cancel deployment", systemImage: "xmark") {
                            await vm.cancelDeployment(deployment, appUUID: appUUID, store: store)
                        }
                        .tint(.red)
                    }
                }
            }
        }
    }
}

#Preview {
    List {
        CoolifyDeploymentList(appUUID: "demo-app-1")
    }
    .darkSchemePreferred()
    .environment(CoolifyAppDetailsVM())
    .environmentObject(ValueStore())
}
