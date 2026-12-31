import Foundation

struct GitHubRepositoryCache {
    let accountID: UUID
    let apiBaseURL: String
    let owner: String
    var defaults: UserDefaults = .standard
    
    func load() -> [GitHubRepository]? {
        guard let data = defaults.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode([GitHubRepository].self, from: data)
    }
    
    func save(_ repositories: [GitHubRepository]) throws {
        defaults.set(try JSONEncoder().encode(repositories), forKey: key)
    }
    
    func remove() {
        defaults.removeObject(forKey: key)
    }
    
    private var key: String {
        "github.repositories.\(accountID).\(apiBaseURL).\(owner)"
    }
}
