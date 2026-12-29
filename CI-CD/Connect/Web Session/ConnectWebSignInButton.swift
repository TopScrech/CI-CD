import ScrechKit

@available(iOS 26, macOS 26, visionOS 26, *)
struct ConnectWebSignInButton: View {
    @State private var showSignIn = false

    let accountID: UUID
    var title: LocalizedStringKey = "Sign in to App Store Connect"

    var body: some View {
        Button(title, systemImage: "person.crop.circle") {
            showSignIn = true
        }
        .foregroundStyle(.primary)
        .sheet(isPresented: $showSignIn) {
            ConnectWebSignInView(accountID: accountID)
                .id(accountID)
        }
    }
}
