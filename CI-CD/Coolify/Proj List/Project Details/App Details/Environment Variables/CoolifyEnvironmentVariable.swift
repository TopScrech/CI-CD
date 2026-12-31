import Foundation

struct CoolifyEnvironmentVariable: Decodable, Identifiable {
    let uuid: String
    let key: String
    var value: String?
    var isPreview: Bool?
    var isBuildtime: Bool?
    var isRuntime: Bool?
    var isLiteral: Bool?
    var isMultiline: Bool?
    var isShownOnce: Bool?

    var id: String { uuid }
}
