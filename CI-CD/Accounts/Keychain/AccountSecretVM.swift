import Foundation
import OSLog
import SwiftData

@Observable
final class AccountSecretVM {
    var secret = ""
    private(set) var errorMessage: String?
    private var savedSecret: String?
    private var account: ProviderAccount?

    func load(account: ProviderAccount) {
        let draftError = saveDraft() ? nil : errorMessage
        self.account = account
        secret = ""
        savedSecret = nil
        errorMessage = draftError

        do {
            let loaded = try account.loadSecret()
            secret = loaded
            savedSecret = loaded
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Keeps typed text when the user leaves without tapping Save, like the other account fields
    ///
    /// An empty draft is ignored, because removing a secret needs an explicit Save
    @discardableResult
    func saveDraft() -> Bool {
        guard !secret.isEmpty, let account, let context = account.modelContext, !account.isDeleted else { return true }

        // The account may have been deleted elsewhere meanwhile
        let id = account.id
        let descriptor = FetchDescriptor<ProviderAccount>(predicate: #Predicate { $0.id == id })
        guard let count = try? context.fetchCount(descriptor), count > 0 else { return true }
        return save(account: account)
    }

    func present(_ error: any Swift.Error) {
        errorMessage = error.localizedDescription
    }

    func save(account: ProviderAccount) -> Bool {
        guard self.account === account else { return false }

        // An untouched field must not erase a secret that failed to load or synced meanwhile
        guard secret != (savedSecret ?? "") else { return true }

        do {
            try account.saveSecret(secret)
            savedSecret = secret
            errorMessage = nil
            return true
        } catch {
            errorMessage = error.localizedDescription
            Logger().error("Failed to save account secret: \(error)")
            return false
        }
    }
}
