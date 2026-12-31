import Foundation

struct AccountSecretMigrationRecord: Codable, Equatable {
    let fingerprint: String
    let copiedAt: Date

    func canErase(now: Date = .now) -> Bool {
        now.timeIntervalSince(copiedAt) >= AccountSecretMigration.eraseDelay
    }

    static func load(accountID: UUID, from defaults: UserDefaults = .standard) -> Self? {
        guard let data = defaults.data(forKey: key(accountID)) else { return nil }
        return try? JSONDecoder().decode(Self.self, from: data)
    }

    func save(accountID: UUID, to defaults: UserDefaults = .standard) throws {
        defaults.set(try JSONEncoder().encode(self), forKey: Self.key(accountID))
    }

    static func remove(accountID: UUID, from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: key(accountID))
    }

    private static func key(_ accountID: UUID) -> String {
        "account_secret_migration.\(accountID)"
    }
}
