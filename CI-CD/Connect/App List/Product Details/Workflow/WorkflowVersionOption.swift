import Foundation

struct WorkflowVersionOption: Identifiable {
    let id: String
    let name: String
    let build: String?

    var isAlias: Bool {
        name == "Latest Release" || name == "Latest Beta or Release"
    }

    var title: String {
        switch name {
        case "Latest Release": String(localized: "Latest Release")
        case "Latest Beta or Release": String(localized: "Latest Beta or Release")
        default: name
        }
    }

    func currentVersion(in versions: [WorkflowVersionOption]) -> String? {
        guard isAlias, let build, !build.isEmpty else { return nil }
        guard let version = versions.first(where: { !$0.isAlias && $0.build == build }) else {
            return build
        }
        return "\(version.name) (\(build))"
    }
}
