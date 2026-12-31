import Foundation
import Testing

struct AccountSecretMigrationTests {
    private final class Storage: AccountSecretStorage {
        var secrets: [UUID: String] = [:]
        var savedAt = Date(timeIntervalSince1970: 1_000)
        var failsToSave = false
        var losesSaves = false

        func load(accountID: UUID) throws -> String? { secrets[accountID] }
        func modifiedAt(accountID: UUID) throws -> Date? { savedAt }

        func save(_ secret: String, accountID: UUID) throws {
            if failsToSave { throw CocoaError(.fileWriteNoPermission) }
            if !losesSaves { secrets[accountID] = secret }
        }

        func delete(accountID: UUID) throws { secrets[accountID] = nil }
    }

    private let accountID = UUID()
    private let storage = Storage()
    private let earlier = Date(timeIntervalSince1970: 500)
    private let later = Date(timeIntervalSince1970: 2_000)

    @Test func copiedSecretOnce() throws {
        let first = try copy("old", changedAt: earlier)
        let second = try copy("old", changedAt: earlier, previous: first)
        #expect(storage.secrets == [accountID: "old"])
        #expect(first == second)
    }

    @Test func keptNewerKeychainSecret() throws {
        storage.secrets[accountID] = "new"
        _ = try copy("old", changedAt: earlier)
        #expect(storage.secrets == [accountID: "new"])
    }

    @Test func adoptedNewerSecretFromOlderVersion() throws {
        storage.secrets[accountID] = "old"
        let previous = try copy("old", changedAt: earlier)
        let record = try copy("new", changedAt: later, previous: previous)
        #expect(storage.secrets == [accountID: "new"])
        #expect(record != previous)
    }

    @Test func ignoredCopiedSecretAfterAccountEdit() throws {
        let previous = try copy("old", changedAt: earlier)
        storage.secrets[accountID] = "new"
        _ = try copy("old", changedAt: later, previous: previous)
        #expect(storage.secrets == [accountID: "new"])
    }

    @Test func keptDeletedSecretDeleted() throws {
        let previous = try copy("old", changedAt: earlier)
        storage.secrets = [:]
        _ = try copy("old", changedAt: later, previous: previous)
        #expect(storage.secrets.isEmpty)
    }

    @Test func adoptedLateSecretOverOwnCopy() throws {
        let previous = try copy("old", changedAt: earlier)
        _ = try copy("late", changedAt: earlier, previous: previous)
        #expect(storage.secrets == [accountID: "late"])
    }

    @Test func delayedErasing() throws {
        let record = try copy("old", changedAt: earlier)
        #expect(!record.canErase(now: record.copiedAt.addingTimeInterval(AccountSecretMigration.eraseDelay - 1)))
        #expect(record.canErase(now: record.copiedAt.addingTimeInterval(AccountSecretMigration.eraseDelay)))
    }

    @Test func reportedFailedSave() {
        storage.failsToSave = true
        #expect(throws: CocoaError.self) { try copy("old", changedAt: earlier) }
    }

    @Test func reportedUnverifiedSave() {
        storage.losesSaves = true
        #expect(throws: CocoaError.self) { try copy("old", changedAt: earlier) }
    }

    private func copy(
        _ secret: String,
        changedAt: Date,
        previous: AccountSecretMigrationRecord? = nil
    ) throws -> AccountSecretMigrationRecord {
        try AccountSecretMigration(storage: storage).copy(
            secret,
            changedAt: changedAt,
            accountID: accountID,
            previous: previous
        )
    }
}
