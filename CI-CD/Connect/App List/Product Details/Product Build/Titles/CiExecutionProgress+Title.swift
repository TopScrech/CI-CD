import SwiftUI
import ASC

extension CiExecutionProgress {
    var title: LocalizedStringKey {
        switch self {
        case .pending: "Pending"
        case .running: "Running"
        case .complete: "Complete"
        }
    }
}
