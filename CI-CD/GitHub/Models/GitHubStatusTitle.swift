import Foundation

enum GitHubStatusTitle {
    static func run(_ status: String?) -> String {
        switch status {
        case "success": String(localized: "Succeeded")
        case "failure": String(localized: "Failed")
        case "cancelled": String(localized: "Canceled")
        case "skipped": String(localized: "Skipped")
        case "timed_out": String(localized: "Timed out")
        case "action_required": String(localized: "Action required")
        case "neutral": String(localized: "Neutral")
        case "stale": String(localized: "Stale")
        case "startup_failure": String(localized: "Startup failure")
        case "queued": String(localized: "Queued")
        case "in_progress": String(localized: "In progress")
        case "completed": String(localized: "Completed")
        case "waiting": String(localized: "Waiting")
        case "requested": String(localized: "Requested")
        case "pending": String(localized: "Pending")
        case let status?: status
        case nil: String(localized: "Unknown")
        }
    }
    
    static func workflow(_ state: String) -> String {
        switch state {
        case "active": String(localized: "Active")
        case "deleted": String(localized: "Deleted")
        case "disabled_fork": String(localized: "Disabled for fork")
        case "disabled_inactivity": String(localized: "Disabled due to inactivity")
        case "disabled_manually": String(localized: "Disabled manually")
        default: state
        }
    }
}
