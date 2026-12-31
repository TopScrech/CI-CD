import Foundation
import Testing

struct RedirectAuthorizationRemoverTests {
    @Test(arguments: [
        ("https://api.github.com/other", true),
        ("https://storage.example.com/artifact.zip", false),
        ("http://api.github.com/other", false),
        ("https://api.github.com:8443/other", false)
    ])
    func sentTokenOnlyToSameOrigin(destination: String, keepsToken: Bool) throws {
        var request = URLRequest(url: try #require(URL(string: destination)))
        request.setValue("Bearer token", forHTTPHeaderField: "Authorization")

        let redirected = RedirectAuthorizationRemover.redirected(request, from: URL(string: "https://api.github.com/artifact"))
        #expect((redirected.value(forHTTPHeaderField: "Authorization") != nil) == keepsToken)
    }
}
