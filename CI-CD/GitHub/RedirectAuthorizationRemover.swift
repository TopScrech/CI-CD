import Foundation

/// GitHub redirects artifact downloads to storage on another host, which must not receive the token
nonisolated final class RedirectAuthorizationRemover: NSObject, URLSessionTaskDelegate {
    func urlSession(
        _ session: URLSession,
        task: URLSessionTask,
        willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest,
        completionHandler: @escaping (URLRequest?) -> Void
    ) {
        completionHandler(Self.redirected(request, from: response.url))
    }

    static func redirected(_ request: URLRequest, from originalURL: URL?) -> URLRequest {
        let isSameOrigin = request.url?.scheme == originalURL?.scheme
            && request.url?.host() == originalURL?.host()
            && request.url?.port == originalURL?.port
        guard !isSameOrigin else { return request }

        var request = request
        request.setValue(nil, forHTTPHeaderField: "Authorization")
        return request
    }
}
