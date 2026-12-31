import Foundation
import OSLog

@Observable
final class GitHubArtifactDownloadVM {
    private(set) var fileURL: URL?
    private(set) var errorMessage: String?
    private(set) var isDownloading = false

    func download(_ artifact: GitHubArtifact, repository: GitHubRepository, store: ValueStore) async {
        guard !isDownloading, !store.githubDemoMode, let account = store.githubAccount, account.isAuthorized else { return }

        isDownloading = true
        errorMessage = nil
        defer { isDownloading = false }

        do {
            fileURL = try await GitHubAPIClient(account: account).downloadArtifact(
                artifact,
                owner: repository.ownerName,
                repository: repository.name
            )
        } catch {
            errorMessage = error.localizedDescription
            Logger().error("Error downloading GitHub artifact: \(error)")
        }
    }
}
