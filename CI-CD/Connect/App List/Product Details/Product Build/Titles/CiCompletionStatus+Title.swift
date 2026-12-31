import SwiftUI
import ASC

extension CiCompletionStatus {
    var title: LocalizedStringKey {
        switch self {
        case .succeeded: "Succeeded"
        case .failed: "Failed"
        case .errored: "Errored"
        case .canceled: "Canceled"
        case .skipped: "Skipped"
        }
    }
}
