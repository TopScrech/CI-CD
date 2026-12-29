import Foundation
import Network

enum CoolifyTransport {
    static func data(for request: URLRequest, account: CoolifyAccountSnapshot, sensitive: Bool = false) async throws -> (Data, URLResponse) {
        guard account.proxyEnabled || sensitive else {
            return try await URLSession.shared.data(for: request)
        }
        let configuration = URLSessionConfiguration.ephemeral
        if account.proxyEnabled {
            guard let credentials = try CoolifyProxyKeychain.load(accountID: account.id) else {
                throw CoolifyProxyError.missingCredentials
            }
            configuration.proxyConfigurations = [try credentials.configuration()]
        }
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }
        do {
            return try await session.data(for: request)
        } catch {
            throw account.proxyEnabled ? CoolifyProxyError.resolving(error) : error
        }
    }
}
