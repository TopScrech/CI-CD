import Foundation

/// Keeps the App Store Connect private key, Coolify API key, or GitHub token of an account
struct AccountSecretKeychain: AccountSecretStorage {
    private let keychain = SyncedKeychain(service: "dev.topscrech.CI-CD.account-secret")

    func load(accountID: UUID) throws -> String? {
        try keychain.load(accountID: accountID).map { String(decoding: $0, as: UTF8.self) }
    }

    func modifiedAt(accountID: UUID) throws -> Date? {
        try keychain.modifiedAt(accountID: accountID)
    }

    func save(_ secret: String, accountID: UUID) throws {
        try keychain.save(Data(secret.utf8), accountID: accountID)
    }

    func delete(accountID: UUID) throws {
        try keychain.delete(accountID: accountID)
    }
}
