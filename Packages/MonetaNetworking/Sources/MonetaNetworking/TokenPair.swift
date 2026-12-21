import Foundation

/// The two tokens that make up a signed-in session.
///
/// The server hands them out as opaque strings, so the client never reads them. Printing a pair,
/// in a log, a crash report or the debugger, shows `<redacted>` and never the values.
public struct TokenPair: Codable, Sendable, Equatable {
    /// Sent with every request that needs a session. Short lived.
    public let accessToken: String

    /// Used only to get a new pair. Each one works once.
    public let refreshToken: String

    public init(accessToken: String, refreshToken: String) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
    }
}

extension TokenPair: CustomStringConvertible, CustomDebugStringConvertible, CustomReflectable {
    public var description: String { "TokenPair(<redacted>)" }
    public var debugDescription: String { description }
    public var customMirror: Mirror { Mirror(self, children: []) }
}
