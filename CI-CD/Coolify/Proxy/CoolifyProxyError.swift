import Foundation

enum CoolifyProxyError: LocalizedError {
    case invalidURL, missingUsername, missingPassword, missingCredentials, connectionFailed
    case keychain(Int32)

    /// URLSession hides a rejected CONNECT, such as HTTP 503 from the proxy, behind a lost connection error
    static func resolving(_ error: any Swift.Error) -> any Swift.Error {
        (error as? URLError)?.code == .networkConnectionLost ? Self.connectionFailed : error
    }

    var errorDescription: String? {
        switch self {
        case .invalidURL:
            String(localized: "Enter an HTTPS proxy URL without a path, username, or password")
        case .missingUsername:
            String(localized: "Enter the proxy username")
        case .missingPassword:
            String(localized: "Enter the proxy password")
        case .missingCredentials:
            String(localized: "Proxy credentials are not available yet — check iCloud Keychain or save them in account settings")
        case .connectionFailed:
            String(localized: "The proxy couldn’t connect to Coolify — check the proxy server or turn it off in account settings")
        case .keychain(let status):
            String(localized: "Couldn’t access proxy settings in iCloud Keychain (\(status))")
        }
    }
}
