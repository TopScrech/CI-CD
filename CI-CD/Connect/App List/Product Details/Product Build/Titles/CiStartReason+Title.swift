import SwiftUI
import ASC

extension CiBuildRun.Attributes.StartReason {
    var title: LocalizedStringKey {
        switch self {
        case .gitRefChange: "Git reference change"
        case .manual: "Manual"
        case .manualRebuild: "Manual rebuild"
        case .pullRequestOpen: "Pull request opened"
        case .pullRequestUpdate: "Pull request updated"
        case .schedule: "Schedule"
        }
    }
}
