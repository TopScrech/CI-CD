import Foundation
import OSLog
import SwiftData

enum AccountDeletion {
    /// Erases Keychain items only after the accounts are gone, so a failed save never leaves an account without its secret
    static func delete(_ accounts: [ProviderAccount], from context: ModelContext) {
        let accountIDs = accounts.map(\.id)
        accounts.forEach(context.delete)

        do {
            try context.save()
        } catch {
            Logger().error("Failed to delete accounts: \(error)")
            context.rollback()
            return
        }

        for accountID in accountIDs {
            do {
                try AccountSecretKeychain().delete(accountID: accountID)
                try CoolifyProxyKeychain.delete(accountID: accountID)
            } catch {
                Logger().error("Failed to delete account secrets: \(error)")
            }

            AccountSecretMigrationRecord.remove(accountID: accountID)
            ConnectProductCache(accountID: accountID).remove()
        }
    }
}
