import Foundation
import Testing

struct CoolifyEnvironmentVariableTests {
    @Test func decodedHiddenValue() throws {
        let data = Data(#"[{"uuid":"secret","key":"API_KEY","is_shown_once":true,"is_preview":true}]"#.utf8)
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let variable = try #require(decoder.decode([CoolifyEnvironmentVariable].self, from: data).first)
        let draft = CoolifyEnvironmentVariableDraft(variable)
        #expect(draft.hasHiddenValue)
        #expect(!draft.isValid)
        draft.replacesHiddenValue = true
        #expect(draft.isValid)
        #expect(draft.isPreview)
    }

    @Test func preservedEmptyValueAndFlags() throws {
        let draft = CoolifyEnvironmentVariableDraft()
        draft.key = "APP_CONFIG"
        draft.value = ""
        draft.isBuildtime = false
        draft.isRuntime = true
        draft.isPreview = true
        draft.isLiteral = true
        draft.isMultiline = true
        draft.isShownOnce = true
        let payload = try #require(JSONSerialization.jsonObject(with: draft.encoded()) as? [String: Any])
        #expect(payload["value"] as? String == "")
        #expect(payload["is_buildtime"] as? Bool == false)
        #expect(payload["is_runtime"] as? Bool == true)
        #expect(payload["is_preview"] as? Bool == true)
        #expect(payload["is_literal"] as? Bool == true)
        #expect(payload["is_multiline"] as? Bool == true)
        #expect(payload["is_shown_once"] as? Bool == true)
    }

    @Test(arguments: ["", "2KEY", "MY KEY", "MY-KEY", "KEY\n", "КЛЮЧ"])
    func rejectedInvalidName(_ key: String) {
        let draft = CoolifyEnvironmentVariableDraft()
        draft.key = key
        #expect(!draft.isValid)
    }

    @Test func preservedUnresolvedReference() throws {
        let variable = CoolifyEnvironmentVariable(uuid: "shared", key: "DATABASE_URL", value: "{{project.DATABASE_URL}}")
        let draft = CoolifyEnvironmentVariableDraft(variable)
        let payload = try #require(JSONSerialization.jsonObject(with: draft.encoded()) as? [String: Any])
        #expect(payload["value"] as? String == "{{project.DATABASE_URL}}")
        #expect(!draft.hasHiddenValue)
        #expect(draft.isValid)
    }
}
