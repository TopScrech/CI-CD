import Foundation
import OSLog

@Observable
final class GitHubRepoDetailsVM {
    var workflows: [GitHubWorkflow] = []
    var runs: [GitHubWorkflowRun] = []
    var errorMessage: String?
    private(set) var hasMoreRuns = false
    private(set) var isLoadingMoreRuns = false
    private(set) var loadMoreRunsError: String?
    private var nextRunsPage = 2
    private var latestRequestID = UUID()
    
    private struct LoadedRuns {
        var items: [GitHubWorkflowRun] = []
        var hasMore = false
        var nextPage = 2
        var requestedNextPage = 2
    }
    
    var hasActiveRun: Bool {
        runs.contains(where: \.isActive)
    }
    
    func fetch(repository: GitHubRepository, store: ValueStore) async {
        let requestID = UUID()
        latestRequestID = requestID
        
        if store.githubDemoMode {
            hasMoreRuns = false
            workflows = [GitHubPreview.workflow]
            runs = [GitHubPreview.workflowRun]
            errorMessage = nil
            return
        }
        
        guard let account = store.githubAccount, account.isAuthorized else {
            workflows = []
            runs = []
            hasMoreRuns = false
            errorMessage = nil
            return
        }
        
        let client = GitHubAPIClient(account: account)
        
        do {
            async let fetchedWorkflows = client.workflows(owner: repository.ownerName, repository: repository.name)
            async let fetchedRuns = loadedRunPages(repository: repository, client: client)
            let (workflows, runs) = try await (fetchedWorkflows, fetchedRuns)
            try Task.checkCancellation()
            guard latestRequestID == requestID, store.githubAccount == account else { return }
            self.workflows = workflows
            updateRuns(runs)
            errorMessage = nil
        } catch {
            guard !Task.isCancelled, latestRequestID == requestID, store.githubAccount == account else { return }
            errorMessage = error.localizedDescription
            Logger().error("Error fetching GitHub Actions data: \(error)")
        }
    }
    
    /// Only reloads runs, because workflows rarely change while a run is in progress
    func refreshRuns(repository: GitHubRepository, store: ValueStore) async {
        guard !store.githubDemoMode, let account = store.githubAccount, account.isAuthorized else { return }
        let requestID = UUID()
        latestRequestID = requestID
        
        do {
            let runs = try await loadedRunPages(repository: repository, client: GitHubAPIClient(account: account))
            try Task.checkCancellation()
            guard latestRequestID == requestID, store.githubAccount == account else { return }
            updateRuns(runs)
            errorMessage = nil
        } catch {
            guard !Task.isCancelled, latestRequestID == requestID, store.githubAccount == account else { return }
            errorMessage = error.localizedDescription
            Logger().error("Error refreshing GitHub runs: \(error)")
        }
    }
    
    func loadMoreRuns(repository: GitHubRepository, store: ValueStore) async {
        guard hasMoreRuns, !isLoadingMoreRuns, !store.githubDemoMode,
              let account = store.githubAccount, account.isAuthorized else { return }
        
        isLoadingMoreRuns = true
        loadMoreRunsError = nil
        defer { isLoadingMoreRuns = false }
        let page = nextRunsPage
        
        do {
            let olderRuns = try await GitHubAPIClient(account: account).workflowRuns(
                owner: repository.ownerName,
                repository: repository.name,
                page: page
            )
            // A refresh may have restarted pagination in the meantime
            guard store.githubAccount == account, nextRunsPage == page else { return }
            runs = PageMerge.appending(olderRuns, to: runs)
            hasMoreRuns = olderRuns.count == GitHubAPIClient.runsPerPage
            nextRunsPage += 1
        } catch {
            guard store.githubAccount == account else { return }
            loadMoreRunsError = error.localizedDescription
            Logger().error("Error loading more GitHub runs: \(error)")
        }
    }
    
    /// Reloads every page the user has opened, because older runs can also be in progress
    private func loadedRunPages(repository: GitHubRepository, client: GitHubAPIClient) async throws -> LoadedRuns {
        var loaded = LoadedRuns()
        loaded.requestedNextPage = nextRunsPage
        
        for page in 1..<loaded.requestedNextPage {
            let runs = try await client.workflowRuns(owner: repository.ownerName, repository: repository.name, page: page)
            loaded.items = PageMerge.appending(runs, to: loaded.items)
            loaded.nextPage = page + 1
            loaded.hasMore = runs.count == GitHubAPIClient.runsPerPage
            if !loaded.hasMore { break }
        }
        
        return loaded
    }
    
    private func updateRuns(_ refreshed: LoadedRuns) {
        // Every opened page was reloaded, unless another one is arriving
        let mayMissPage = isLoadingMoreRuns || nextRunsPage > refreshed.requestedNextPage
        let merged = PageMerge(refreshed: refreshed.items, existing: mayMissPage ? runs : [], hasMore: refreshed.hasMore)
        runs = merged.items
        
        if !merged.keptOlderItems {
            hasMoreRuns = refreshed.hasMore
            nextRunsPage = refreshed.nextPage
        }
    }
    
    func dispatch(_ workflow: GitHubWorkflow, repository: GitHubRepository, store: ValueStore) async {
        if store.githubDemoMode {
            runs.insert(GitHubPreview.workflowRun, at: 0)
            return
        }
        
        guard let account = store.githubAccount, account.isAuthorized else { return }
        
        do {
            try await GitHubAPIClient(account: account).dispatchWorkflow(
                owner: repository.ownerName,
                repository: repository.name,
                workflowID: workflow.id,
                ref: repository.defaultBranch
            )
            await fetchStartedRun(repository: repository, store: store)
        } catch {
            errorMessage = error.localizedDescription
            Logger().error("Error dispatching GitHub workflow: \(error)")
        }
    }
    
    /// GitHub updates its run list shortly after accepting a request
    private func fetchStartedRun(repository: GitHubRepository, store: ValueStore) async {
        for _ in 0..<3 {
            try? await Task.sleep(for: .seconds(2))
            await fetch(repository: repository, store: store)
            // Live refresh continues from here
            if hasActiveRun { return }
        }
    }
    
    func rerun(_ run: GitHubWorkflowRun, repository: GitHubRepository, store: ValueStore) async {
        guard !store.githubDemoMode else { return }
        guard let account = store.githubAccount, account.isAuthorized else { return }
        
        do {
            try await GitHubAPIClient(account: account).rerun(
                owner: repository.ownerName,
                repository: repository.name,
                runID: run.id
            )
            await fetchStartedRun(repository: repository, store: store)
        } catch {
            errorMessage = error.localizedDescription
            Logger().error("Error rerunning GitHub workflow: \(error)")
        }
    }
    
    func cancel(_ run: GitHubWorkflowRun, repository: GitHubRepository, store: ValueStore) async {
        guard !store.githubDemoMode else { return }
        guard let account = store.githubAccount, account.isAuthorized else { return }
        
        do {
            try await GitHubAPIClient(account: account).cancel(
                owner: repository.ownerName,
                repository: repository.name,
                runID: run.id
            )
            await fetch(repository: repository, store: store)
        } catch {
            errorMessage = error.localizedDescription
            Logger().error("Error cancelling GitHub workflow: \(error)")
        }
    }
}
