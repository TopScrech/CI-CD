import Foundation

enum CoolifyAPIError: LocalizedError {
    case invalidResponse
    case requestFailed(statusCode: Int, message: String?)

    /// HTTP 403 is excluded because it can also mean an IP allowlist rejection
    var isUnauthorized: Bool {
        if case .requestFailed(statusCode: 401, _) = self { true } else { false }
    }
    
    var errorDescription: String? {
        switch self {
        case .invalidResponse:
            String(localized: "Coolify returned an invalid response")
        case .requestFailed(let statusCode, let message):
            if let message, !message.isEmpty {
                String(localized: "Coolify request failed (HTTP \(statusCode)): \(message)")
            } else {
                String(localized: "Coolify request failed (HTTP \(statusCode))")
            }
        }
    }
}
