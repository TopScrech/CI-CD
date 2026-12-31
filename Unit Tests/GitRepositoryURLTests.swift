import Foundation
import Testing

struct GitRepositoryURLTests {
    @Test(arguments: [
        ("owner/repo", "https://github.com/owner/repo"),
        ("owner/repo.git", "https://github.com/owner/repo"),
        ("https://gitlab.example.com:8443/owner/repo.git", "https://gitlab.example.com:8443/owner/repo"),
        ("https://user:secret@github.com/owner/repo", "https://github.com/owner/repo"),
        ("git@github.com:owner/repo.git", "https://github.com/owner/repo"),
        ("ssh://git@git.example.com:2222/owner/repo.git", "https://git.example.com/owner/repo")
    ])
    func convertedToWebURL(repository: String, expected: String) {
        #expect(GitRepositoryURL.webURL(for: repository)?.absoluteString == expected)
    }
}
