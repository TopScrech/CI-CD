import SwiftUI

struct GitHubRepoList: View {
    @State private var vm = GitHubRepoListVM()
    @EnvironmentObject private var store: ValueStore
    
    @State private var sheetAuth = false
    @State private var refreshTask: Task<Void, Never>?
    
    var body: some View {
        List {
            if store.githubDemoMode || store.githubAuthorized {
                if let errorMessage = vm.errorMessage {
                    ProjectListErrorView(message: errorMessage) {
                        store.bumpRefreshToken(for: .github)
                    } openSettings: {
                        sheetAuth = true
                    }
                }
                
                ForEach(vm.repositories) {
                    GitHubRepoRow($0)
                }
            } else {
                ProjectListCredentialsUnavailableView(serviceName: "GitHub") {
                    sheetAuth = true
                }
            }
        }
        .animation(.default, value: vm.repositories.count)
        .scrollIndicators(.hidden)
        .refreshableTask {
            refreshRepositories()
        }
        .onChange(of: store.githubAccount?.id) {
            refreshRepositories()
        }
        .onChange(of: store.githubDemoMode) {
            refreshRepositories()
        }
        .onChange(of: store.githubRefreshToken) {
            refreshRepositories()
        }
        .sheet($sheetAuth) {
            NavigationStack {
                GitHubAuthView {
                    refreshRepositories()
                }
            }
        }
    }
    
    private func refreshRepositories() {
        // Switching accounts triggers several observers, so only keep the latest request
        refreshTask?.cancel()
        refreshTask = Task {
            await vm.fetchRepositories(store: store)
        }
    }
}

#Preview {
    GitHubRepoList()
        .darkSchemePreferred()
        .environmentObject(ValueStore())
}
