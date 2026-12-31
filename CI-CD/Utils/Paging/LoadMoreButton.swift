import ScrechKit

struct LoadMoreButton: View {
    let isLoading: Bool
    let errorMessage: String?
    let action: @MainActor @Sendable () async -> Void

    var body: some View {
        AsyncButton(action: action) {
            HStack {
                Text("Load more")

                if isLoading {
                    Spacer()
                    ProgressView()
                }
            }
        }
        .disabled(isLoading)

        if let errorMessage {
            Text(errorMessage)
                .footnote()
                .foregroundStyle(.red)
        }
    }
}
