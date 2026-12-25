import Core
import Foundation

/// Keeps the signed-in person's profile next to their tokens, so the app can open before the server has answered
/// (ADR 035). It is saved for the current session only, and goes together with the tokens.
struct KeychainProfileStore {
    static let key = "session.profile"
    private static let version = 1

    private struct Envelope: Codable {
        let version: Int
        let id: String
        let email: String
        let displayName: String
        let memberSince: Date

        /// `v` is short on purpose: it is the name stored in the Keychain item.
        enum CodingKeys: String, CodingKey {
            case version = "v"
            case id, email, displayName, memberSince
        }
    }

    let keychain: any KeychainStoring

    /// Nil when there is none or it cannot be read. The app then asks the server first, as it does without one.
    func load() -> UserProfile? {
        guard let data = try? keychain.data(for: Self.key),
              let saved = try? JSONDecoder().decode(Envelope.self, from: data), saved.version == Self.version
        else { return nil }
        return UserProfile(
            id: saved.id, email: saved.email, displayName: saved.displayName, memberSince: saved.memberSince
        )
    }

    func save(_ profile: UserProfile) throws {
        let envelope = Envelope(
            version: Self.version, id: profile.id, email: profile.email, displayName: profile.displayName,
            memberSince: profile.memberSince
        )
        try keychain.set(JSONEncoder().encode(envelope), for: Self.key)
    }

    func clear() throws {
        try keychain.remove(Self.key)
    }
}
