import ScrechKit

/// `ornamentDismissButton()` only shows a button on visionOS, other platforms need one in the toolbar
struct AccountSheetCloseButton: ViewModifier {
    @Environment(\.dismiss) private var dismiss
    
    func body(content: Content) -> some View {
#if os(visionOS)
        content
            .ornamentDismissButton()
#else
        content
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Close", systemImage: "xmark") {
                        dismiss()
                    }
                    .labelStyle(.iconOnly)
                }
            }
#endif
    }
}

extension View {
    func accountSheetCloseButton() -> some View {
        modifier(AccountSheetCloseButton())
    }
}
