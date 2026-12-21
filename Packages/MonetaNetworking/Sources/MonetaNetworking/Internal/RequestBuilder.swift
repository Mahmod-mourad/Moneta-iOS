import Foundation

/// Turns an ``Endpoint`` into a `URLRequest`. It adds no credentials: that is the auth interceptor's job.
struct RequestBuilder: Sendable {
    let baseURL: URL
    let defaultTimeout: Duration

    func build(_ endpoint: Endpoint<some Any>, requestID: String) throws(APIError) -> URLRequest {
        let url = try makeURL(path: endpoint.path, query: endpoint.query)
        var request = URLRequest(url: url, timeoutInterval: (endpoint.timeout ?? defaultTimeout).timeInterval)
        request.httpMethod = endpoint.method.rawValue
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue(requestID, forHTTPHeaderField: "X-Request-ID")

        if let body = endpoint.body {
            guard endpoint.method.allowsBody else { throw .invalidRequest }
            do {
                request.httpBody = try JSONCoding.makeEncoder().encode(body)
            } catch {
                throw .invalidRequest
            }
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        return request
    }

    private func makeURL(path: String, query: [URLQueryItem]) throws(APIError) -> URL {
        let segments = path.split(separator: "/", omittingEmptySubsequences: false).dropFirst()
        guard path.hasPrefix("/"), !segments.contains(where: { $0 == ".." || $0 == "." }),
              var components = URLComponents(url: baseURL, resolvingAgainstBaseURL: false)
        else { throw .invalidRequest }

        let basePath = components.percentEncodedPath.hasSuffix("/")
            ? String(components.percentEncodedPath.dropLast())
            : components.percentEncodedPath
        let encodedPath = path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? path
        components.percentEncodedPath = basePath + encodedPath
        components.percentEncodedQuery = query.isEmpty ? nil : Self.encode(query)

        guard let url = components.url else { throw .invalidRequest }
        return url
    }

    /// `+`, `&` and `=` are legal in a query, but they mean something to the server, so values
    /// that contain them must be escaped.
    private static let queryAllowed: CharacterSet = {
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#")
        return allowed
    }()

    private static func encode(_ items: [URLQueryItem]) -> String {
        items.map { item in
            let name = item.name.addingPercentEncoding(withAllowedCharacters: queryAllowed) ?? item.name
            guard let value = item.value else { return name }
            return name + "=" + (value.addingPercentEncoding(withAllowedCharacters: queryAllowed) ?? value)
        }
        .joined(separator: "&")
    }
}
