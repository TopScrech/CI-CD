import Foundation

protocol AccountSecretStorage {
    func load(accountID: UUID) throws -> String?
    func modifiedAt(accountID: UUID) throws -> Date?
    func save(_ secret: String, accountID: UUID) throws
    func delete(accountID: UUID) throws
}
