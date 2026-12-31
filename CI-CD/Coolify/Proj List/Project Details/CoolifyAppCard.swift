import ScrechKit

struct CoolifyAppCard: View {
    @State private var vm = CoolifyAppVM()
    @State private var appDetailsVM = CoolifyAppDetailsVM()
    @Environment(\.openURL) private var openURL
    @EnvironmentObject private var store: ValueStore
    
    private let app: CoolifyApp
    
    init(_ app: CoolifyApp) {
        self.app = app
    }
    
    var body: some View {
        NavigationLink {
            CoolifyAppDetails(app)
                .environment(appDetailsVM)
        } label: {
            VStack(alignment: .leading) {
                Text(app.name)
                
                if let description = app.description, !description.isEmpty {
                    Text(description)
                        .footnote()
                        .secondary()
                }
            }
        }
        .task {
            appDetailsVM.newName = app.name
        }
        .contextMenu {
            CoolifyAppActionButtons(app: app)
                .environment(vm)
            
            if let url = app.gitRepoURL {
                Button(url.host() == "github.com" ? "Open on GitHub" : "Open", systemImage: "link") {
                    openURL(url)
                }
            }
        }
        .coolifyAppActionAlerts(app)
        .environment(vm)
    }
}
