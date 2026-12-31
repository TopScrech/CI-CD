import Foundation
import ASC

struct ConnectProductCache {
    let accountID: UUID
    var defaults: UserDefaults = .standard

    func load() -> [CiProduct]? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode([CiProduct].self, from: data)
    }

    func save(_ products: [CiProduct]) throws {
        defaults.set(try JSONEncoder().encode(products), forKey: key)
    }

    func remove() {
        defaults.removeObject(forKey: key)
    }

    /// Older versions shared one cache between all accounts
    static func removeSharedCache(from defaults: UserDefaults = .standard) {
        defaults.removeObject(forKey: "products")
    }

    private var key: String {
        "connect.products.\(accountID)"
    }
}
