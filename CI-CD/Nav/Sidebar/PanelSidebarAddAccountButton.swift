import ScrechKit

struct PanelSidebarAddAccountButton: View {
    @State private var managementDestination: AccountProvider?
    
    var body: some View {
        Menu {
            Button(AccountProvider.connect.title, image: .appStoreConnect) {
                managementDestination = .connect
            }
            
            Button(AccountProvider.coolify.title, image: .coolify) {
                managementDestination = .coolify
            }
            
            Button(AccountProvider.github.title, image: .gitHub) {
                managementDestination = .github
            }
        } label: {
            HStack(spacing: 10) {
                Text("Add account")
                    .subheadline(.semibold)
                
                Spacer(minLength: 0)
                
                Image(systemName: "plus")
                    .subheadline(.semibold)
                    .frame(width: 22)
            }
            .foregroundStyle(.foreground)
            .padding(.horizontal, 10)
            .contentShape(.rect)
        }
        .menuStyle(.button)
        .buttonStyle(.plain)
        .sheet(item: $managementDestination) {
            switch $0 {
            case .connect:
                NavigationStack {
                    ConnectAuthView(showsAccountPicker: false, addsAccount: true)
                }
                
            case .coolify:
                NavigationStack {
                    CoolifyAuthView(showsAccountPicker: false, addsAccount: true)
                }
                
            case .github:
                NavigationStack {
                    GitHubAuthView(showsAccountPicker: false, addsAccount: true)
                }
            }
        }
    }
}
