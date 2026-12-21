import Core
import Foundation
import MonetaNetworking

/// Keeps the session's tokens in one Keychain item: a versioned JSON blob, so the pair is always
/// written and read together (ADR 006).
struct KeychainTokenPersistence: TokenPersistence {
    static let defaultKey = "session.tokens"
    private static let version = 1

    private struct Envelope: Codable {
        let version: Int
        let accessToken: String
        let refreshToken: String

        /// `v` is short on purpose: it is the name stored in the Keychain item.
        enum CodingKeys: String, CodingKey {
            case version = "v"
            case accessToken
            case refreshToken
        }
    }

    private let keychain: any KeychainStoring
    private let key: String

    init(keychain: any KeychainStoring, key: String = defaultKey) {
        self.keychain = keychain
        self.key = key
    }

    /// An item that cannot be read, such as one from a newer version of the app, is removed and
    /// counts as "no session". Keeping it would fail the same way on every launch.
    func load() throws -> TokenPair? {
        guard let data = try keychain.data(for: key) else { return nil }
        do {
            let envelope = try JSONDecoder().decode(Envelope.self, from: data)
            guard envelope.version == Self.version else { throw CocoaError(.coderInvalidValue) }
            return TokenPair(accessToken: envelope.accessToken, refreshToken: envelope.refreshToken)
        } catch {
            try keychain.remove(key)
            return nil
        }
    }

    func save(_ pair: TokenPair) throws {
        let envelope = Envelope(version: Self.version, accessToken: pair.accessToken, refreshToken: pair.refreshToken)
        try keychain.set(JSONEncoder().encode(envelope), for: key)
    }

    func clear() throws {
        try keychain.remove(key)
    }
}
