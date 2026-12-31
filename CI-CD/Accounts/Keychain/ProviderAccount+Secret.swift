import Foundation
import OSLog

@MainActor
extension ProviderAccount {
    /// The secret as older versions saved it, synced through CloudKit
    private var legacySecret: String {
        get {
            switch provider {
            case .connect: privateKey
            case .coolify: coolifyAPIKey
            case .github: githubToken
            }
        }
        set {
            switch provider {
            case .connect: privateKey = newValue
            case .coolify: coolifyAPIKey = newValue
            case .github: githubToken = newValue
            }
        }
    }

    /// Returns whether the account changed and needs saving
    func migrateSecretToKeychain(storage: any AccountSecretStorage = AccountSecretKeychain()) -> Bool {
        guard !legacySecret.isEmpty else { return false }

        do {
            let previous = AccountSecretMigrationRecord.load(accountID: id)
            let record = try AccountSecretMigration(storage: storage).copy(
                legacySecret,
                changedAt: updatedAt,
                accountID: id,
                previous: previous
            )

            // Never erase the only copy
            if try record.canErase() && storage.load(accountID: id)?.isEmpty == false {
                legacySecret = ""
                return true
            }

            if record != previous {
                try record.save(accountID: id)
            }
            return false
        } catch {
            // Keep the old copy, so the account still works and the migration can run again
            Logger().error("Failed to move account secret to Keychain: \(error)")
            return false
        }
    }

    func loadSecret(storage: any AccountSecretStorage = AccountSecretKeychain()) throws -> String {
        if let secret = try storage.load(accountID: id), !secret.isEmpty {
            return secret
        }
        return legacySecret
    }

    var hasKeychainSecret: Bool {
        (try? AccountSecretKeychain().load(accountID: id))?.isEmpty == false
    }

    func loadSecretForSnapshot() -> String {
        do {
            return try loadSecret()
        } catch {
            Logger().error("Failed to load account secret: \(error)")
            return legacySecret
        }
    }

    func saveSecret(_ secret: String, storage: any AccountSecretStorage = AccountSecretKeychain()) throws {
        if secret.isEmpty {
            try storage.delete(accountID: id)
        } else {
            try storage.save(secret, accountID: id)
        }
        // The migration record stays, so a late sync cannot bring the old secret back
        legacySecret = ""
    }
}
