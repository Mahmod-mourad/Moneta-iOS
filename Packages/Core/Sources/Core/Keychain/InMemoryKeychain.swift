import Foundation
import Synchronization

/// A ``KeychainStoring`` that keeps values in memory and forgets them when the object goes away.
///
/// For unit tests, SwiftUI previews and UI tests. It follows the same rules as the real
/// Keychain, and both run the same contract tests.
public final class InMemoryKeychain: KeychainStoring {
    private let storage = Mutex<[String: Data]>([:])

    public init() {}

    public func data(for key: String) throws -> Data? {
        storage.withLock { $0[key] }
    }

    public func set(_ data: Data, for key: String) throws {
        storage.withLock { $0[key] = data }
    }

    public func remove(_ key: String) throws {
        storage.withLock { $0[key] = nil }
    }
}
