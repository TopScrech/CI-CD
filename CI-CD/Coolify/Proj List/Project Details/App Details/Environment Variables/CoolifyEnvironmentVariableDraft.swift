import Foundation

@Observable
final class CoolifyEnvironmentVariableDraft: Identifiable {
    let id = UUID()
    var key: String
    var value: String
    var isPreview: Bool
    var isBuildtime: Bool
    var isRuntime: Bool
    var isLiteral: Bool
    var isMultiline: Bool
    var isShownOnce: Bool
    var replacesHiddenValue = false
    let original: CoolifyEnvironmentVariable?

    init(_ variable: CoolifyEnvironmentVariable? = nil) {
        original = variable
        key = variable?.key ?? ""
        value = variable?.value ?? ""
        isPreview = variable?.isPreview ?? false
        isBuildtime = variable?.isBuildtime ?? true
        isRuntime = variable?.isRuntime ?? true
        isLiteral = variable?.isLiteral ?? false
        isMultiline = variable?.isMultiline ?? false
        isShownOnce = variable?.isShownOnce ?? false
    }

    var hasHiddenValue: Bool {
        original != nil && original?.value == nil
    }

    var isValid: Bool {
        let characters = Array(key.utf8)
        guard let first = characters.first,
              first == 95 || (65...90).contains(first) || (97...122).contains(first)
        else { return false }
        return characters.allSatisfy {
            $0 == 95 || (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0)
        } && (!hasHiddenValue || replacesHiddenValue)
    }

    func encoded() throws -> Data {
        let payload = CoolifyEnvironmentVariableRequest(
            key: key, value: value, isPreview: isPreview,
            isBuildtime: isBuildtime, isRuntime: isRuntime,
            isLiteral: isLiteral, isMultiline: isMultiline,
            isShownOnce: isShownOnce
        )
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        return try encoder.encode(payload)
    }
}
