import Foundation
import ASC

/// Short descriptions of App Store Connect failures, because the SDK's messages include URLs and raw responses
enum ConnectAPIError {
    static func isUnauthorized(_ error: any Swift.Error) -> Bool {
        if case APIProvider.Error.requestFailure(401, _, _) = error { true } else { false }
    }

    static func message(for error: any Swift.Error) -> String {
        switch error {
        case APIProvider.Error.requestFailure(401, _, _):
            return String(localized: "App Store Connect rejected the API key — check the issuer ID, key ID, and private key")

        case APIProvider.Error.requestFailure(let statusCode, let response, _):
            if let details = response?.errors?.first {
                return String(localized: "App Store Connect request failed (HTTP \(statusCode)): \(details.detail ?? details.title)")
            }
            return String(localized: "App Store Connect request failed (HTTP \(statusCode))")

        case APIProvider.Error.requestExecutorError(let underlyingError):
            return underlyingError.localizedDescription

        case is APIProvider.Error:
            return String(localized: "App Store Connect returned an invalid response")

        case is JWT.Error:
            return String(localized: "The private key is invalid — import the .p8 file again")

        default:
            return error.localizedDescription
        }
    }
}
