import ScrechKit

struct GitHubArtifactRow: View {
    @State private var vm = GitHubArtifactDownloadVM()
    @EnvironmentObject private var store: ValueStore
    
    private let artifact: GitHubArtifact
    private let repository: GitHubRepository
    
    init(_ artifact: GitHubArtifact, repository: GitHubRepository) {
        self.artifact = artifact
        self.repository = repository
    }
    
    var body: some View {
        VStack(alignment: .leading) {
            HStack {
                Text(artifact.name)
                    .headline()
                
                Spacer()
                
                if artifact.expired {
                    Text("Expired")
                        .caption()
                        .secondary()
                } else if vm.isDownloading {
                    ProgressView()
                } else if let fileURL = vm.fileURL {
                    ShareLink(item: fileURL)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                } else if !store.githubDemoMode {
                    AsyncButton("Download", systemImage: "arrow.down.circle", action: download)
                        .labelStyle(.iconOnly)
                        .buttonStyle(.borderless)
                }
            }
            
            LabeledContent("Size", value: artifact.sizeInBytes.formatted(.byteCount(style: .file)))
            
            if let expiresAt = artifact.expiresAt {
                LabeledContent("Expires") {
                    Text(expiresAt, format: .dateTime)
                }
            }
            
            if let errorMessage = vm.errorMessage {
                Text(errorMessage)
                    .footnote()
                    .foregroundStyle(.red)
            }
        }
    }
    
    private func download() async {
        await vm.download(artifact, repository: repository, store: store)
    }
}

#Preview {
    List {
        GitHubArtifactRow(GitHubPreview.artifact, repository: GitHubPreview.repository)
    }
    .darkSchemePreferred()
    .environmentObject(ValueStore())
}
