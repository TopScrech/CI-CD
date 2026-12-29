import Foundation
import OSLog

@Observable
final class ConnectUsageVM {
    private(set) var plan: ConnectUsagePlan?
    private(set) var isLoading = false
    private(set) var errorMessage: String?
    private(set) var requiresSignIn = false
    private var requestID = UUID()
    @ObservationIgnored private var accountID: UUID?
    @ObservationIgnored private var loadTask: Task<Void, Never>?

    func reset() {
        loadTask?.cancel()
        loadTask = nil
        requestID = UUID()
        accountID = nil
        plan = nil
        isLoading = false
        errorMessage = nil
        requiresSignIn = false
    }

    // Owns the task so an ended refresh gesture or a closed tab can't cancel the check
    func refresh(account: ConnectAccountSnapshot?, restart: Bool = false) {
        guard let account, !account.demoMode else {
            reset()
            return
        }
        if accountID != account.id {
            reset()
            accountID = account.id
        } else if isLoading, !restart {
            return
        }
        guard #available(iOS 26, macOS 26, visionOS 26, *) else { return }
        guard let provider = ConnectWebSession.provider(accountID: account.id) else {
            reset()
            return
        }
        loadTask?.cancel()
        let requestID = UUID()
        self.requestID = requestID
        isLoading = true
        loadTask = Task {
            await load(accountID: account.id, provider: provider, requestID: requestID)
        }
    }

    // Keeps the previous result visible until the new one arrives
    @available(iOS 26, macOS 26, visionOS 26, *)
    private func load(accountID: UUID, provider: ConnectWebProvider, requestID: UUID) async {
        guard self.requestID == requestID else { return }
        defer { if self.requestID == requestID { isLoading = false } }
        let key = "connect.web.usage.\(accountID).\(provider.publicProviderId)"
        plan = UserDefaults.standard.data(forKey: key).flatMap {
            try? JSONDecoder().decode(ConnectUsagePlan.self, from: $0)
        }
        let start = ContinuousClock.now
        do {
            let plan = try await ConnectWebClient.usage(accountID: accountID, provider: provider)
            guard self.requestID == requestID,
                  ConnectWebSession.provider(accountID: accountID) == provider else { return }
            self.plan = plan
            Logger().notice("Quota refreshed after \(ContinuousClock.now - start, privacy: .public)")
            errorMessage = nil
            requiresSignIn = false
            UserDefaults.standard.set(try JSONEncoder().encode(plan), forKey: key)
        } catch {
            guard self.requestID == requestID else { return }
            requiresSignIn = (error as? ConnectWebError)?.requiresSignIn == true
            Logger().notice("Quota check failed after \(ContinuousClock.now - start, privacy: .public), requires sign in: \(self.requiresSignIn)")
            errorMessage = requiresSignIn ? nil : String(localized: "Could not refresh quota")
        }
    }
}
