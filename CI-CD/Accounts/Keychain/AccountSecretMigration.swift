import CryptoKit
import Foundation

/// Copies secrets saved by older versions to the Keychain
struct AccountSecretMigration {
    /// Other devices need time to update and copy the secret before it is erased from CloudKit
    static let eraseDelay: TimeInterval = 30 * 24 * 60 * 60

    let storage: any AccountSecretStorage

    /// - Parameters:
    ///   - changedAt: When the account was last edited
    ///   - previous: The record returned by the last copy on this device
    func copy(
        _ legacySecret: String,
        changedAt: Date,
        accountID: UUID,
        previous: AccountSecretMigrationRecord?,
        now: Date = .now
    ) throws -> AccountSecretMigrationRecord {
        let record = AccountSecretMigrationRecord(fingerprint: Self.fingerprint(of: legacySecret), copiedAt: now)
        // Already copied once, so a different or missing Keychain value is a later change
        if let previous, previous.fingerprint == record.fingerprint { return previous }

        let current = try storage.load(accountID: accountID) ?? ""

        if !current.isEmpty {
            if current == legacySecret { return record }

            // An older version on another device can still save a newer secret
            // Dates only matter when the Keychain holds something other than this device's last copy
            let isOwnCopy = previous?.fingerprint == Self.fingerprint(of: current)
            if !isOwnCopy, let savedAt = try storage.modifiedAt(accountID: accountID), savedAt >= changedAt {
                return record
            }
        }

        try storage.save(legacySecret, accountID: accountID)

        guard try storage.load(accountID: accountID) == legacySecret else {
            throw CocoaError(.fileWriteUnknown)
        }
        return record
    }

    private static func fingerprint(of secret: String) -> String {
        SHA256.hash(data: Data(secret.utf8)).map { String($0, radix: 16) }.joined(separator: "-")
    }
}
