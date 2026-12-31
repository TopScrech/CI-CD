import SwiftUI

struct GitHubArtifactList: View {
    let repository: GitHubRepository
    let artifacts: [GitHubArtifact]
    let errorMessage: String?
    
    var body: some View {
        List {
            if let errorMessage {
                ContentUnavailableView("GitHub error", systemImage: "exclamationmark.triangle", description: Text(errorMessage))
            }
            
            ForEach(artifacts) {
                GitHubArtifactRow($0, repository: repository)
            }
        }
        .overlay {
            if artifacts.isEmpty && errorMessage == nil {
                ContentUnavailableView("No artifacts found", systemImage: "archivebox")
            }
        }
    }
}

#Preview {
    GitHubArtifactList(repository: GitHubPreview.repository, artifacts: [GitHubPreview.artifact], errorMessage: nil)
        .darkSchemePreferred()
        .environmentObject(ValueStore())
}
