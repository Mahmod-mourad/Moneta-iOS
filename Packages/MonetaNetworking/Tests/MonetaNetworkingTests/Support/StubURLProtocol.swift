import Foundation
import Synchronization

/// A fake network for testing the real `URLSession` code path. Each test registers a stub and
/// puts its id in the `X-Stub-ID` header, so tests can run in parallel without sharing state.
final class StubURLProtocol: URLProtocol {
    enum Stub: Sendable {
        case response(status: Int, headers: [String: String], body: Data)
        case failure(URLError.Code)
        case nonHTTP
        case redirect(to: URL)
        /// Never answers. `onStart` is called once the request reached the network layer.
        case hang(onStart: @Sendable () -> Void)
    }

    struct Captured: Sendable {
        let method: String?
        let headers: [String: String]
        let body: Data?
    }

    static let idHeader = "X-Stub-ID"
    private static let stubs = Mutex<[String: Stub]>([:])
    private static let captured = Mutex<[String: Captured]>([:])

    static func register(_ stub: Stub) -> String {
        let id = UUID().uuidString
        stubs.withLock { $0[id] = stub }
        return id
    }

    static func captured(_ id: String) -> Captured? {
        captured.withLock { $0[id] }
    }

    /// A request to `http://stub.test/path` that carries the stub id.
    static func makeRequest(stubID: String, method: String = "GET") throws -> URLRequest {
        guard let url = URL(string: "http://stub.test/path") else { throw URLError(.badURL) }
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(stubID, forHTTPHeaderField: idHeader)
        return request
    }

    override static func canInit(with _: URLRequest) -> Bool { true }
    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let id = request.value(forHTTPHeaderField: Self.idHeader),
              let stub = Self.stubs.withLock({ $0[id] }),
              let url = request.url
        else {
            client?.urlProtocol(self, didFailWithError: URLError(.unknown))
            return
        }
        Self.captured.withLock {
            $0[id] = Captured(
                method: request.httpMethod,
                headers: request.allHTTPHeaderFields ?? [:],
                body: Self.readBody(request.httpBodyStream)
            )
        }
        switch stub {
        case let .response(status, headers, body): deliver(url: url, status: status, headers: headers, body: body)
        case let .failure(code): client?.urlProtocol(self, didFailWithError: URLError(code))
        case .nonHTTP: deliverNonHTTP(url: url)
        case let .redirect(target): redirect(from: url, to: target)
        case let .hang(onStart): onStart()
        }
    }

    private func deliver(url: URL, status: Int, headers: [String: String], body: Data) {
        guard let response = HTTPURLResponse(
            url: url,
            statusCode: status,
            httpVersion: "HTTP/1.1",
            headerFields: headers
        ) else {
            client?.urlProtocol(self, didFailWithError: URLError(.badServerResponse))
            return
        }
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: body)
        client?.urlProtocolDidFinishLoading(self)
    }

    private func deliverNonHTTP(url: URL) {
        let response = URLResponse(url: url, mimeType: "text/plain", expectedContentLength: 0, textEncodingName: nil)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocolDidFinishLoading(self)
    }

    /// Offers the redirect to `URLSession`. If the session refuses it, the 3xx itself is the answer,
    /// as with a real server. If the session follows it, the next request has no stub id and fails.
    private func redirect(from url: URL, to target: URL) {
        let headers = ["Location": target.absoluteString]
        guard let response = HTTPURLResponse(url: url, statusCode: 302, httpVersion: "HTTP/1.1", headerFields: headers)
        else {
            return
        }
        client?.urlProtocol(self, wasRedirectedTo: URLRequest(url: target), redirectResponse: response)
        deliver(url: url, status: 302, headers: headers, body: Data())
    }

    private static func readBody(_ stream: InputStream?) -> Data? {
        guard let stream else { return nil }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(buffer, count: count)
        }
        return data
    }
}
