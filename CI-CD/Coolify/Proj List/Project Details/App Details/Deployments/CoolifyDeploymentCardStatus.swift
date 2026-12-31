import SwiftUI

struct CoolifyDeploymentCardStatus: View {
    private let status: DeploymentStatus
    
    init(_ status: DeploymentStatus) {
        self.status = status
    }
    
    private var statusText: LocalizedStringKey {
        switch status {
        case .finished: "Success"
        case .failed: "Failed"
        case .queued: "Queued"
        case .running: "Running"
        case .canceled: "Canceled"
        case .skipped: "Skipped"
        case .unknown: "Unknown"
        }
    }
    
    var body: some View {
        Text(statusText)
    }
}

#Preview {
    CoolifyDeploymentCardStatus(.finished)
}
