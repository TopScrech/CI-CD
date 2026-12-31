import SwiftUI

/// Repeats an action while something is running and the view is visible in the foreground
struct LiveRefresh: ViewModifier {
    @Environment(\.scenePhase) private var scenePhase

    let isActive: Bool
    let interval: Duration
    let action: () async -> Void

    private var shouldRefresh: Bool {
        isActive && scenePhase == .active
    }

    func body(content: Content) -> some View {
        content
            .task(id: shouldRefresh) {
                guard shouldRefresh else { return }

                while !Task.isCancelled {
                    do {
                        try await Task.sleep(for: interval)
                    } catch {
                        return
                    }

                    // The action may end the activity and cancel this task before loading everything
                    await Task { await action() }.value
                }
            }
    }
}

extension View {
    func liveRefresh(while isActive: Bool, every interval: Duration, action: @escaping () async -> Void) -> some View {
        modifier(LiveRefresh(isActive: isActive, interval: interval, action: action))
    }
}
