/// Where the session's tokens are kept between launches. The app supplies the Keychain version.
///
/// Calls are synchronous and quick. ``TokenStore`` is the only caller, so they never overlap.
public protocol TokenPersistence: Sendable {
    /// The saved pair, or `nil` when nothing is saved.
    func load() throws -> TokenPair?
    func save(_ pair: TokenPair) throws
    func clear() throws
}
