import Core
import Foundation

/// A Keychain that refuses every call, like a device that has not been unlocked since it restarted.
struct FailingKeychain: KeychainStoring {
    func data(for _: String) throws -> Data? { throw KeychainError.interactionNotAllowed }
    func set(_: Data, for _: String) throws { throw KeychainError.interactionNotAllowed }
    func remove(_: String) throws { throw KeychainError.interactionNotAllowed }
}
