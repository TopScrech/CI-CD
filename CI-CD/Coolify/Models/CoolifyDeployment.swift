import SwiftUI

struct DeploymentResponse: Decodable {
    let deployments: [CoolifyDeployment]
}

struct CoolifyDeployment: Identifiable, Codable {
    var id: Int
    let uuid: String?
    var status: DeploymentStatus
    let createdAt: String?
    let updatedAt: String?
    let commitMessage: String?
    let logs: String?
    
    enum CodingKeys: String, CodingKey {
        case id, status, createdAt, updatedAt, commitMessage, logs
        case uuid = "deploymentUuid"
    }
    
    var createdDate: Date? {
        Self.parseDate(createdAt)
    }
    
    var updatedDate: Date? {
        Self.parseDate(updatedAt)
    }
    
    var finishedDate: Date? {
        guard status == .finished else {
            return nil
        }
        
        return updatedDate
    }
    
    var createdAtText: String? {
        guard let createdDate else {
            return nil
        }
        
        return createdDate.formatted(.dateTime)
    }
    
    var finishedDateText: String? {
        guard let finishedDate else {
            return nil
        }
        
        return finishedDate.formatted(.dateTime)
    }
    
    var finishedAgoText: String? {
        guard let finishedDate else {
            return nil
        }
        
        return Self.relativeFormatter.localizedString(for: finishedDate, relativeTo: .now)
    }
    
    var durationText: String? {
        guard let createdDate, let finishedDate, finishedDate >= createdDate else {
            return nil
        }
        
        return Self.durationText(from: finishedDate.timeIntervalSince(createdDate))
    }
    
    private static let dateParsers = [
        ISO8601DateFormatter.internetDateTime,
        ISO8601DateFormatter.internetDateTimeFractionalSeconds
    ]
    
    private static let relativeFormatter = RelativeDateTimeFormatter()
    
    private static func parseDate(_ value: String?) -> Date? {
        guard let value, !value.isEmpty else {
            return nil
        }
        
        return dateParsers.lazy.compactMap { $0.date(from: value) }.first
    }
    
    private static func durationText(from interval: TimeInterval) -> String {
        Duration.seconds(interval.rounded()).formatted(
            .units(allowed: [.hours, .minutes, .seconds], width: .narrow, maximumUnitCount: 2)
        )
    }
}

extension CoolifyDeployment {
    /// Used by caches saved before Coolify's `deployment_uuid` was read
    private enum LegacyCodingKeys: String, CodingKey {
        case uuid
    }
    
    init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let legacyValues = try decoder.container(keyedBy: LegacyCodingKeys.self)
        
        id = try values.decode(Int.self, forKey: .id)
        uuid = try values.decodeIfPresent(String.self, forKey: .uuid)
            ?? legacyValues.decodeIfPresent(String.self, forKey: .uuid)
        status = try values.decode(DeploymentStatus.self, forKey: .status)
        createdAt = try values.decodeIfPresent(String.self, forKey: .createdAt)
        updatedAt = try values.decodeIfPresent(String.self, forKey: .updatedAt)
        commitMessage = try values.decodeIfPresent(String.self, forKey: .commitMessage)
        logs = try values.decodeIfPresent(String.self, forKey: .logs)
    }
}

private extension ISO8601DateFormatter {
    static let internetDateTime: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()
    
    static let internetDateTimeFractionalSeconds: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}
