import Foundation
import OSLog

@Observable
final class GitHubRepoListVM {
    var repositories: [GitHubRepository] = []
    var errorMessage: String?
    private var latestRequestID = UUID()
    private var repositoriesAccount: GitHubAccountSnapshot?
    
    func fetchRepositories(store: ValueStore) async {
        let requestID = UUID()
        latestRequestID = requestID
        errorMessage = nil
        
        if repositoriesAccount != store.githubAccount {
            repositories = []
            repositoriesAccount = store.githubAccount
            
            if let account = repositoriesAccount, account.isAuthorized, !account.demoMode {
                repositories = cache(for: account).load() ?? []
            }
        }
        
        if store.githubDemoMode {
            repositories = [GitHubPreview.repository]
            return
        }
        
        guard let account = store.githubAccount, account.isAuthorized else {
            repositories = []
            return
        }
        
        do {
            let fetchedRepositories = try await GitHubAPIClient(account: account).repositories()
            try Task.checkCancellation()
            guard latestRequestID == requestID, store.githubAccount == account else { return }
            
            repositories = fetchedRepositories
            saveCache(for: account)
        } catch {
            guard !Task.isCancelled, latestRequestID == requestID, store.githubAccount == account else { return }
            
            // The cache only speeds up loading, so don't show it after a failure
            repositories = []
            
            if let apiError = error as? GitHubAPIError, apiError.isUnauthorized {
                cache(for: account).remove()
            }
            
            errorMessage = error.localizedDescription
            Logger().error("Error fetching GitHub repositories: \(error)")
        }
    }
    
    private func saveCache(for account: GitHubAccountSnapshot) {
        do {
            try cache(for: account).save(repositories)
        } catch {
            Logger().error("Failed to cache GitHub repositories: \(error)")
        }
    }
    
    private func cache(for account: GitHubAccountSnapshot) -> GitHubRepositoryCache {
        GitHubRepositoryCache(accountID: account.id, apiBaseURL: account.apiBaseURL, owner: account.owner)
    }
}
