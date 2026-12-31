import Foundation

struct SyncedKeychainError: LocalizedError {
    let status: Int32

    var errorDescription: String? {
        String(localized: "Couldn’t access credentials in iCloud Keychain (\(status))")
    }
}
