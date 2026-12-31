import Foundation

enum GitRepositoryURL {
    /// Converts `owner/repo`, HTTPS, and SSH repository addresses to a web page URL
    static func webURL(for repository: String) -> URL? {
        let address = repository
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacing(#/\.git/?$/#, with: "")
        
        if address.contains("://") {
            guard let components = URLComponents(string: address), let host = components.host else {
                return nil
            }
            
            let isWebURL = components.scheme == "https" || components.scheme == "http"
            var webURL = URLComponents()
            webURL.scheme = isWebURL ? components.scheme : "https"
            webURL.host = host
            // An SSH port does not serve the website
            webURL.port = isWebURL ? components.port : nil
            webURL.path = components.path
            return webURL.url
        }
        
        if let match = address.wholeMatch(of: #/(?:[^@/]+@)?([^:/]+):/?(.+)/#) {
            return URL(string: "https://\(match.1)/\(match.2)")
        }
        
        return URL(string: "https://github.com/\(address)")
    }
}
