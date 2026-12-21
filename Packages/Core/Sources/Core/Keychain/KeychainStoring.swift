import Foundation

/// A place that keeps small secrets, such as tokens, by key.
///
/// The real implementation is ``SystemKeychain``. Tests and previews use
/// ``InMemoryKeychain``. The calls are synchronous and can block, so call them from an
/// actor or a background task, never from the main actor.
public protocol KeychainStoring: Sendable {
    /// The stored value, or `nil` when the key was never written or was removed.
    func data(for key: String) throws -> Data?

    /// Stores the value, replacing any existing one. The write is all or nothing.
    func set(_ data: Data, for key: String) throws

    /// Deletes the value. Removing a key that does not exist is not an error.
    func remove(_ key: String) throws
}

/// A Keychain call failed. It carries only the system status code, never the stored data.
public enum KeychainError: Error, Equatable, Sendable {
    /// The item cannot be read now, usually because the device has not been unlocked since it restarted.
    case interactionNotAllowed
    /// Any other `OSStatus` the Security framework returned.
    case unexpectedStatus(Int32)
}
