import ASC

extension CiBuildRun {
    var isActive: Bool {
        attributes?.executionProgress == .pending || attributes?.executionProgress == .running
    }
}
