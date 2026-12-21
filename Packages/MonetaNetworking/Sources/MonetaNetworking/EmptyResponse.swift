/// The response type for calls that return nothing, such as a `204 No Content`.
///
/// Any body the server sends is ignored.
public struct EmptyResponse: Decodable, Sendable, Equatable {
    public init() {}

    public init(from _: any Decoder) throws {}
}
