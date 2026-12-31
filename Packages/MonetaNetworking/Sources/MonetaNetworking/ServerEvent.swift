import Foundation

/// One thing the server says in the middle of an answer (`text/event-stream`).
public struct ServerEvent: Sendable, Equatable {
    public let name: String

    /// JSON, not checked yet.
    public let data: Data

    public init(name: String, data: Data) {
        self.name = name
        self.data = data
    }

    /// - Throws: ``APIError/decoding`` when the data is something else.
    public func decoded<Value: Decodable>(as _: Value.Type) throws(APIError) -> Value {
        do {
            return try JSONCoding.makeDecoder().decode(Value.self, from: data)
        } catch {
            throw .decoding
        }
    }
}
