import Foundation

enum CoolifyProxyKeychain {
    private static let keychain = SyncedKeychain(service: "dev.topscrech.CI-CD.coolify-proxy")

    static func load(accountID: UUID) throws -> CoolifyProxyCredentials? {
        do {
            guard let data = try keychain.load(accountID: accountID) else { return nil }
            return try JSONDecoder().decode(CoolifyProxyCredentials.self, from: data)
        } catch let error as SyncedKeychainError {
            throw CoolifyProxyError.keychain(error.status)
        }
    }

    static func save(_ credentials: CoolifyProxyCredentials, accountID: UUID) throws {
        do {
            try keychain.save(JSONEncoder().encode(credentials), accountID: accountID)
        } catch let error as SyncedKeychainError {
            throw CoolifyProxyError.keychain(error.status)
        }
    }

    static func delete(accountID: UUID) throws {
        try keychain.delete(accountID: accountID)
    }
}
