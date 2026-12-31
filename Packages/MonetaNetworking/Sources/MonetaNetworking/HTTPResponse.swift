import Foundation

/// What came back from the server, before it is checked or decoded.
public struct HTTPResponse: Sendable, Equatable {
    public let status: Int

    /// Header values by lowercase name.
    public let headers: [String: String]

    public let data: Data

    public init(status: Int, headers: [String: String] = [:], data: Data = Data()) {
        self.status = status
        self.headers = Dictionary(
            headers.map { ($0.key.lowercased(), $0.value) },
            uniquingKeysWith: { first, _ in first }
        )
        self.data = data
    }

    var isSuccess: Bool { (200 ... 299).contains(status) }

    /// The value of a header. The name is not case sensitive.
    public func header(_ name: String) -> String? {
        headers[name.lowercased()]
    }
}
