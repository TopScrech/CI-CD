import Foundation

struct CoolifyAPIClient {
    let account: CoolifyAccountSnapshot

    func get<Value: Decodable>(_ type: Value.Type, from url: URL?) async throws -> Value {
        let request = try CoolifyAPIRequest.make(url, method: "GET", apiKey: account.apiKey)
        let (data, response) = try await CoolifyTransport.data(for: request, account: account)
        return try CoolifyAPIResponse.decode(type, from: data, response: response)
    }

    @discardableResult
    func post(_ url: URL?) async throws -> CoolifyActionResponse? {
        let request = try CoolifyAPIRequest.action(url, apiKey: account.apiKey)
        let (data, response) = try await CoolifyTransport.data(for: request, account: account)
        try CoolifyAPIResponse.validate(data, response: response)
        return try? CoolifyAPIResponse.decode(CoolifyActionResponse.self, from: data, response: response)
    }
}
