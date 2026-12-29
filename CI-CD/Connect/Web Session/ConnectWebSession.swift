import SwiftUI
import WebKit

@available(iOS 26.0, macOS 26.0, visionOS 26.0, *)
enum ConnectWebSession {
    static func makePage(accountID: UUID) -> WebPage {
        var configuration = WebPage.Configuration()
        configuration.websiteDataStore = .init(forIdentifier: accountID)
        return WebPage(configuration: configuration)
    }

    static func provider(accountID: UUID) -> ConnectWebProvider? {
        guard let data = UserDefaults.standard.data(forKey: key(accountID)) else { return nil }
        return try? JSONDecoder().decode(ConnectWebProvider.self, from: data)
    }

    static func connect(page: WebPage, accountID: UUID) async throws -> ConnectWebProvider {
        try await ConnectWebSessionQueue.withAccess(accountID: accountID) {
            let provider = try await currentProvider(page: page, accountID: accountID)
            let cookies = await WKWebsiteDataStore(forIdentifier: accountID).httpCookieStore.allCookies()
            try Task.checkCancellation()
            try ConnectWebSessionKeychain.save(cookies, accountID: accountID)
            UserDefaults.standard.set(try JSONEncoder().encode(provider), forKey: key(accountID))
            return provider
        }
    }

    static func currentProvider(page: WebPage, accountID: UUID) async throws -> ConnectWebProvider {
        guard page.url?.scheme == "https", page.url?.host == "appstoreconnect.apple.com" else {
            throw ConnectWebError.signInRequired
        }
        return try await ConnectWebClient.currentProvider(accountID: accountID)
    }

    static func disconnect(accountID: UUID) async throws {
        try await ConnectWebSessionQueue.withAccess(accountID: accountID) {
            try ConnectWebSessionKeychain.delete(accountID: accountID)
            UserDefaults.standard.removeObject(forKey: key(accountID))
            let cachePrefix = "connect.web.build.\(accountID)."
            for key in UserDefaults.standard.dictionaryRepresentation().keys where key.hasPrefix(cachePrefix) || key.hasPrefix("connect.web.usage.\(accountID).") {
                UserDefaults.standard.removeObject(forKey: key)
            }
            let store = WKWebsiteDataStore(forIdentifier: accountID)
            await store.removeData(ofTypes: WKWebsiteDataStore.allWebsiteDataTypes(), modifiedSince: .distantPast)
        }
    }

    static func restoreCookies(accountID: UUID) async throws -> [HTTPCookie] {
        let store = WKWebsiteDataStore(forIdentifier: accountID).httpCookieStore
        let current = await store.allCookies()
        let saved = try ConnectWebSessionKeychain.load(accountID: accountID)
        let cookies = ConnectWebCookie.merge(saved: saved, current: current)
        for cookie in cookies {
            await store.setCookie(cookie)
        }
        return cookies
    }

    // The caller holds the account queue throughout recovery and the retry
    static func recover(accountID: UUID, provider: ConnectWebProvider) async throws {
        let page = makePage(accountID: accountID)
        guard let url = URL(string: "https://appstoreconnect.apple.com/") else {
            throw ConnectWebError.signInRequired
        }
        // The load's event sequence may never end, so ask for the session instead of awaiting it
        page.load(URLRequest(url: url, timeoutInterval: 10))
        defer { page.stopLoading() }
        let current = try await renewedProvider(page: page, accountID: accountID)
        guard current.publicProviderId == provider.publicProviderId else {
            throw ConnectWebError.wrongTeam
        }
        let cookies = await WKWebsiteDataStore(forIdentifier: accountID).httpCookieStore.allCookies()
        try Task.checkCancellation()
        try ConnectWebSessionKeychain.save(cookies, accountID: accountID)
    }

    // The page renews the session with redirects, so keep asking for a short while
    private static func renewedProvider(page: WebPage, accountID: UUID) async throws -> ConnectWebProvider {
        let deadline = ContinuousClock.now + .seconds(10)
        while true {
            try await Task.sleep(for: .seconds(1))
            do {
                return try await currentProvider(page: page, accountID: accountID)
            } catch ConnectWebError.signInRequired where ContinuousClock.now < deadline {
                continue
            }
        }
    }

    private static func key(_ accountID: UUID) -> String {
        "connect.web.provider.\(accountID)"
    }
}
