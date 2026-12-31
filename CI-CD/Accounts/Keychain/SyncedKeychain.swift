import Foundation
import Security

/// Stores one iCloud Keychain item per account
struct SyncedKeychain {
    let service: String

    func load(accountID: UUID) throws -> Data? {
        var query = query(accountID: accountID)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw SyncedKeychainError(status: status) }
        return result as? Data
    }

    func modifiedAt(accountID: UUID) throws -> Date? {
        var query = query(accountID: accountID)
        query[kSecReturnAttributes as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw SyncedKeychainError(status: status) }
        return (result as? [String: Any])?[kSecAttrModificationDate as String] as? Date
    }

    func save(_ data: Data, accountID: UUID) throws {
        let query = query(accountID: accountID)
        let attributes: [String: Any] = [
            kSecValueData as String: data,
            kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlocked
        ]

        let status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            let item = query.merging(attributes) { _, new in new }
            let addStatus = SecItemAdd(item as CFDictionary, nil)
            guard addStatus == errSecSuccess else { throw SyncedKeychainError(status: addStatus) }
        } else if status != errSecSuccess {
            throw SyncedKeychainError(status: status)
        }
    }

    func delete(accountID: UUID) throws {
        let status = SecItemDelete(query(accountID: accountID) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw SyncedKeychainError(status: status)
        }
    }

    private func query(accountID: UUID) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: accountID.uuidString,
            kSecAttrSynchronizable as String: true
        ]
    }
}
