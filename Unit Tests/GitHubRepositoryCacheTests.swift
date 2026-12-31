import Foundation
import Testing

struct GitHubRepositoryCacheTests {
    @Test func persistedRepositoriesAndIsolatedAccountsServersAndOwners() throws {
        let suite = "GitHubRepositoryCacheTests.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        
        let accountID = UUID()
        let server = "https://api.github.com"
        let cache = GitHubRepositoryCache(accountID: accountID, apiBaseURL: server, owner: "", defaults: defaults)
        let repositories = [GitHubRepository(
            id: 1,
            name: "app",
            fullName: "owner/app",
            privateRepository: true,
            htmlURL: nil,
            description: nil,
            defaultBranch: "main",
            owner: GitHubRepositoryOwner(login: "owner")
        )]
        try cache.save(repositories)
        
        #expect(cache.load() == repositories)
        #expect(GitHubRepositoryCache(accountID: UUID(), apiBaseURL: server, owner: "", defaults: defaults).load() == nil)
        #expect(GitHubRepositoryCache(accountID: accountID, apiBaseURL: "https://other.example", owner: "", defaults: defaults).load() == nil)
        #expect(GitHubRepositoryCache(accountID: accountID, apiBaseURL: server, owner: "other", defaults: defaults).load() == nil)
        
        try cache.save([])
        #expect(cache.load() == [])

        cache.remove()
        #expect(cache.load() == nil)
    }
}
