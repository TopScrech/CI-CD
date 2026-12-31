import SwiftUI
import ASC

extension CiIssue.Attributes.IssueType {
    var title: LocalizedStringKey {
        switch self {
        case .analyzerWarning: "Analyzer warning"
        case .error: "Error"
        case .testFailure: "Test failure"
        case .warning: "Warning"
        }
    }
}
