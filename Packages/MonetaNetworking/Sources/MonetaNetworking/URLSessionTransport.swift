import Foundation

/// The default ``HTTPTransport``, built on `URLSession`.
///
/// It is set up for an API client, not a browser:
/// - nothing is cached and no cookies are kept, so no response or session data stays on disk;
/// - TLS 1.2 or newer, and a hard limit of 30 seconds for a whole request;
/// - redirects are never followed, so a bearer token cannot be sent to another address. A 3xx
///   comes back as the answer and is reported as ``APIError/unexpectedStatus(_:)``.
public struct URLSessionTransport: HTTPTransport {
    let session: URLSession

    public init() {
        self.init(configuration: .ephemeral)
    }

    init(configuration: URLSessionConfiguration) {
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
        session = URLSession(configuration: configuration)
    }

    var configuration: URLSessionConfiguration { session.configuration }

    public func send(_ request: URLRequest) async throws -> HTTPResponse {
        do {
            let (data, response) = try await session.data(for: request, delegate: RedirectRefuser())
            guard let http = response as? HTTPURLResponse else { throw APIError.invalidResponse }
            return HTTPResponse(status: http.statusCode, headers: Self.headers(of: http), data: data)
        } catch {
            throw TransportErrors.normalize(error)
        }
    }

    private static func headers(of response: HTTPURLResponse) -> [String: String] {
        var headers: [String: String] = [:]
        for (name, value) in response.allHeaderFields {
            if let name = name as? String, let value = value as? String { headers[name] = value }
        }
        return headers
    }
}

/// Answers "no" to every redirect, so the 3xx response itself is returned.
private final class RedirectRefuser: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(
        _: URLSession,
        task _: URLSessionTask,
        willPerformHTTPRedirection _: HTTPURLResponse,
        newRequest _: URLRequest
    ) async -> URLRequest? {
        nil
    }
}
