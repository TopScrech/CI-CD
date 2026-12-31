import Foundation

enum CoolifyAPIRequest {
    /// Coolify 4.2 and newer reject GET for actions, while older versions accept both
    static func action(_ url: URL?, apiKey: String) throws -> URLRequest {
        try make(url, method: "POST", apiKey: apiKey)
    }

    static func make(_ url: URL?, method: String, apiKey: String) throws -> URLRequest {
        guard let url else {
            throw URLError(.badURL)
        }

        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("Bearer \(apiKey.trimmingCharacters(in: .whitespacesAndNewlines))", forHTTPHeaderField: "Authorization")
        return request
    }
}
