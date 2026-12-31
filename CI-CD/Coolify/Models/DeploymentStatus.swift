import SwiftUI

enum DeploymentStatus: String, Codable {
    case finished, failed, queued, skipped, unknown
    case running = "in_progress"
    case canceled = "cancelled-by-user"
    
    /// A status added by a newer Coolify version must not break the whole deployment list
    init(from decoder: any Decoder) throws {
        let value = try decoder.singleValueContainer().decode(String.self)
        self = Self(rawValue: value) ?? .unknown
    }
    
    var isActive: Bool {
        self == .queued || self == .running
    }
    
    var color: Color {
        switch self {
        case .finished: .green
        case .failed: .red
        case .running: .orange
        default: .gray
        }
    }
}
