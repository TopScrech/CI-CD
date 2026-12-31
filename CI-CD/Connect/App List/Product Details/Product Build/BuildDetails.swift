import ScrechKit
import ASC

struct BuildDetails: View {
    @Environment(BuildVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    
    @Environment(AppVM.self) private var productVM
    
    @State private var actionError = ActionErrorVM()
    private let initialBuild: CiBuildRun
    
    init(_ build: CiBuildRun) {
        initialBuild = build
    }
    
    private var build: CiBuildRun {
        productVM.builds.first { $0.id == initialBuild.id } ?? initialBuild
    }
    
    var body: some View {
        List {
            if let errorMessage = vm.errorMessage {
                Section {
                    Text("Couldn’t load build")
                        .headline()
                    
                    Text(errorMessage)
                        .subheadline()
                        .secondary()
                }
            }
            
            BuildDetailsProgress(build)
            
            Section {
                if let startedReason = build.attributes?.startReason {
                    LabeledContent("Start condition") {
                        Text(startedReason.title)
                    }
                }
                
                if let created = build.attributes?.createdDate {
                    HStack {
                        Text("Created")
                        
                        Spacer()
                        
                        BuildDateView(date: created)
                            .secondary()
                    }
                }
                
                if let started = build.attributes?.startedDate {
                    HStack {
                        Text("Started")
                        
                        Spacer()
                        
                        BuildDateView(date: started)
                            .secondary()
                    }
                }
                
                if let finished = build.attributes?.finishedDate {
                    HStack {
                        Text("Finished")
                        
                        Spacer()
                        
                        BuildDateView(date: finished)
                            .secondary()
                    }
                }
            }
            
            Section {
                BuildTimingView(build: build)
            }

            BuildCommitDetails(build)
            
            if !vm.actions.isEmpty {
                Section("Build actions") {
                    ForEach(vm.actions) {
                        ActionCard($0)
                    }
                }
            }
        }
        .navigationTitle("Build \(build.attributes?.number?.description ?? "")")
        .toolbar {
            BuildDetailsToolbar(build: build)
        }
        .actionErrorAlert(actionError)
        .foregroundStyle(.foreground)
        .scrollIndicators(.never)
        .liveRefresh(while: build.isActive && !store.connectDemoMode, every: .seconds(10), action: refresh)
        .refreshableTask(refresh)
        .onChange(of: store.connectAccount?.id) {
            vm.reset()
            load()
        }
        .onChange(of: store.connectDemoMode) {
            vm.reset()
            load()
        }
        .onChange(of: store.connectRefreshToken) {
            vm.reset()
            load()
        }
    }
    
    private func load() {
        Task {
            await refresh()
        }
    }
    
    private func refresh() async {
        await vm.refresh(initialBuild.id, productVM: productVM, store: store)
    }
}

#Preview {
    NavigationStack {
        BuildDetails(CiBuildRun.preview)
    }
    .darkSchemePreferred()
    .environment(BuildVM())
    .environment(AppVM())
    .environmentObject(ValueStore())
}
