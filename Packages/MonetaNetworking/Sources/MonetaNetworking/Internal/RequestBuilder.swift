import Foundation

/// Turns an ``Endpoint`` into a `URLRequest`. It adds no credentials: that is the auth interceptor's job.
struct RequestBuilder: Sendable {
    let baseURL: URL
    let defaultTimeout: Duration

    func build(
        _ endpoint: Endpoint<some Any>, requestID: String, accept: String = "application/json"
    ) throws(APIError) -> URLRequest {
        let url = try makeURL(path: endpoint.path, query: endpoint.query)
        var request = URLRequest(url: url, timeoutInterval: (endpoint.timeout ?? defaultTimeout).timeInterval)
        request.httpMethod = endpoint.method.rawValue
        request.setValue(accept, forHTTPHeaderField: "Accept")
        request.setValue(requestID, forHTTPHeaderField: "X-Request-ID")
        request.setValue(TraceParent.header(requestID: requestID), forHTTPHeaderField: TraceParent.name)
        try apply(endpoint.headers, to: &request)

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

    private static let reservedHeaders: Set<String> = [
        "authorization", "accept", "content-type", "x-request-id", "host", "content-length", TraceParent.name
    ]

    private static func isHeaderNameByte(_ byte: UInt8) -> Bool {
        switch byte {
        case UInt8(ascii: "a") ... UInt8(ascii: "z"), UInt8(ascii: "A") ... UInt8(ascii: "Z"),
             UInt8(ascii: "0") ... UInt8(ascii: "9"), UInt8(ascii: "-"): true
        default: false
        }
    }

    /// Custom headers must have a plain token name and a value without line breaks, and must not
    /// replace one the client sets itself.
    private func apply(_ headers: [String: String], to request: inout URLRequest) throws(APIError) {
        for (name, value) in headers {
            let tokenCharacters = name.utf8.allSatisfy(Self.isHeaderNameByte)
            guard !name.isEmpty, tokenCharacters, !Self.reservedHeaders.contains(name.lowercased()),
                  !value.utf8.contains(where: { $0 < 0x20 || $0 == 0x7F })
            else { throw .invalidRequest }
            request.setValue(value, forHTTPHeaderField: name)
        }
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
