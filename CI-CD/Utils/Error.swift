import Foundation

nonisolated enum Error: String, Throwable {
    case timeout, processingFailed, donwloadURLNotFound
    
    var message: String {
        switch self {
        case .timeout: String(localized: "Timed out waiting for download URL")
        case .processingFailed: String(localized: "Processing failed")
        case .donwloadURLNotFound: String(localized: "Download URL not found")
        }
    }
    
    var errorDescription: String? {
        message
    }
}

nonisolated public protocol Throwable: LocalizedError {
    var message: String { get }
}
