import Foundation
import OSLog

@Observable
final class GitHubRunDetailsVM {
    private(set) var run: GitHubWorkflowRun?
    var jobs: [GitHubWorkflowJob] = []
    var artifacts: [GitHubArtifact] = []
    var errorMessage: String?
    
    func fetch(run: GitHubWorkflowRun, repository: GitHubRepository, store: ValueStore) async {
        if store.githubDemoMode {
            jobs = [GitHubPreview.job]
            artifacts = [GitHubPreview.artifact]
            errorMessage = nil
            return
        }
        
        guard let account = store.githubAccount, account.isAuthorized else {
            jobs = []
            artifacts = []
            errorMessage = nil
            return
        }
        
        let client = GitHubAPIClient(account: account)
        
        do {
            async let fetchedRun = client.workflowRun(owner: repository.ownerName, repository: repository.name, runID: run.id)
            async let fetchedJobs = client.workflowJobs(owner: repository.ownerName, repository: repository.name, runID: run.id)
            async let fetchedArtifacts = client.artifacts(owner: repository.ownerName, repository: repository.name, runID: run.id)
            
            let (refreshedRun, jobs, artifacts) = try await (fetchedRun, fetchedJobs, fetchedArtifacts)
            try Task.checkCancellation()
            guard store.githubAccount == account else { return }
            self.run = refreshedRun
            self.jobs = jobs
            self.artifacts = artifacts
            errorMessage = nil
        } catch {
            guard !Task.isCancelled, store.githubAccount == account else { return }
            errorMessage = error.localizedDescription
            Logger().error("Error fetching GitHub run details: \(error)")
        }
    }
}
