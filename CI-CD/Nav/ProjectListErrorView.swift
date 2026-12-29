import ScrechKit

struct ProjectListErrorView: View {
    let message: String
    let retry: () -> Void
    let openSettings: () -> Void
    
    var body: some View {
        Section {
            Label {
                VStack(alignment: .leading) {
                    Text("Couldn’t load projects")
                        .headline()
                    
                    Text(message)
                        .subheadline()
                        .secondary()
                }
            } icon: {
                Image(systemName: "exclamationmark.triangle")
                    .secondary()
            }
            .accessibilityElement(children: .combine)
            
            Button("Retry", systemImage: "arrow.clockwise", action: retry)
            
            Button("Account settings", systemImage: "gear", action: openSettings)
        }
        // List rows avoid the oversized icon-only buttons ContentUnavailableView produces here
        .labelStyle(.titleAndIcon)
    }
}

#Preview {
    List {
        ProjectListErrorView(message: "The proxy couldn’t connect to Coolify — check the proxy server or turn it off in account settings") {} openSettings: {}
    }
    .darkSchemePreferred()
}
