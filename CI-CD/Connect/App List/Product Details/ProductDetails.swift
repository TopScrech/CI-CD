import ScrechKit
import ASC

struct ProductDetails: View {
    @Environment(AppVM.self) private var vm
    @EnvironmentObject private var store: ValueStore
    
    private let product: CiProduct
    
    init(_ product: CiProduct) {
        self.product = product
    }
    
    private var authors: [CiGitUser] {
        Array(Set(vm.builds.compactMap(\.attributes?.sourceCommit?.author)))
    }
    
    private var filteredBuilds: [CiBuildRun] {
        if let selectedAuthor {
            vm.builds.filter {
                $0.attributes?.sourceCommit?.author?.displayName == selectedAuthor.displayName
            }
        } else {
            vm.builds
        }
    }
    
    @State private var selectedAuthor: CiGitUser?
    
    var body: some View {
        List {
            if let errorMessage = vm.buildsError ?? vm.workflowsError {
                Section {
                    VStack(alignment: .leading) {
                        Text("Couldn’t load builds")
                            .headline()
                        
                        Text(errorMessage)
                            .subheadline()
                            .secondary()
                    }
                    
                    AsyncButton("Retry", systemImage: "arrow.clockwise", action: refresh)
                }
            }
            
            if !vm.workflows.isEmpty {
                Section("Workflows") {
                    ForEach(vm.workflows) { workflow in
                        NavigationLink(value: WorkflowRoute(id: workflow.id)) {
                            WorkflowCard(workflow)
                        }
                    }
                }
            }
            
            if vm.primaryRepos.count > 0 {
                Section("Primary repositories") {
                    ForEach(vm.primaryRepos) {
                        RepoCard($0)
                    }
                }
            }
            
            if vm.additionalRepos.count > 0 {
                Section("Additional repositories") {
                    ForEach(vm.additionalRepos) {
                        RepoCard($0)
                    }
                }
            }
            
            if vm.builds.isEmpty {
                if vm.buildsError == nil {
                    ContentUnavailableView("No builds found", systemImage: "hammer.fill")
                }
            } else {
                Section {
                    ForEach(filteredBuilds.reversed()) {
                        BuildCard($0)
                    }
                    
                    if vm.hasMoreBuilds {
                        LoadMoreButton(isLoading: vm.isLoadingMoreBuilds, errorMessage: vm.loadMoreBuildsError) {
                            await vm.loadMoreBuilds(product.id, store: store)
                        }
                    }
                }
            }
        }
        .navigationDestination(for: WorkflowRoute.self) { route in
            if let workflow = vm.workflows.first(where: { $0.id == route.id }) {
                WorkflowEditorView(workflow)
                    .environment(vm)
            }
        }
        .animation(.default, value: selectedAuthor)
        .animation(.default, value: filteredBuilds.count)
        .navigationTitle(product.attributes?.name ?? "")
        .toolbar {
            Menu {
                Section {
                    Button {
                        selectedAuthor = nil
                    } label: {
                        Text("All")
                        
                        if selectedAuthor == nil {
                            Image(systemName: "checkmark")
                        }
                    }
                }
                
                ForEach(authors, id: \.self) { author in
                    Button {
                        selectedAuthor = author
                    } label: {
                        Text(author.displayName ?? String(localized: "Unknown author"))
                        
                        if selectedAuthor == author {
                            Image(systemName: "checkmark")
                        }
                    }
                }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
                    .symbolVariant(selectedAuthor == nil ? .none : .fill)
            }
        }
        .liveRefresh(while: vm.hasActiveBuild && !store.connectDemoMode, every: .seconds(15)) {
            try? await vm.fetchBuilds(product.id, store: store)
        }
        .refreshableTask {
            await refresh()
        }
        .onChange(of: store.connectAccount?.id) {
            Task {
                await refresh()
            }
        }
        .onChange(of: store.connectDemoMode) {
            Task {
                await refresh()
            }
        }
        .onChange(of: store.connectRefreshToken) {
            Task {
                await refresh()
            }
        }
    }

    private func refresh() async {
        let productID = product.id

        vm.restoreLatestBuild(productID, store: store)
        vm.restoreRepositories(productID, store: store)

        if store.connectDemoMode {
            vm.builds = [CiBuildRun.preview]
            return
        }

        async let workflows: () = vm.fetchWorkflows(productID, store: store)
        async let builds: () = vm.fetchBuilds(productID, store: store)
        async let primary: () = vm.primaryRepositories(productID, store: store)
        async let additional: () = vm.additionalRepositories(productID, store: store)

        _ = try? await (workflows, builds, primary, additional)
    }
}

#Preview {
    NavigationStack {
        ProductDetails(CiProduct.preview)
    }
    .environmentObject(ValueStore())
    .environment(AppVM())
    .darkSchemePreferred()
}
