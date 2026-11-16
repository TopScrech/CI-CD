import Foundation

struct CoolifyEnvironmentVariableRequest: Encodable {
    let key: String
    let value: String
    let isPreview: Bool
    let isBuildtime: Bool
    let isRuntime: Bool
    let isLiteral: Bool
    let isMultiline: Bool
    let isShownOnce: Bool
}
