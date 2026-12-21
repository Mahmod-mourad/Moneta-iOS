import Core
import Foundation

/// Keeps the "app lock is on" choice in the Keychain (ADR 006 and ADR 007). The lock is on when
/// the item exists. Whatever the item holds, a value nobody expected cannot switch the lock off.
struct KeychainAppLockRepository: AppLockRepository {
    static let defaultKey = "applock.enabled"

    private let keychain: any KeychainStoring
    private let key: String

    init(keychain: any KeychainStoring, key: String = defaultKey) {
        self.keychain = keychain
        self.key = key
    }

    func isEnabled() throws -> Bool {
        try keychain.data(for: key) != nil
    }

    func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try keychain.set(Data([1]), for: key)
        } else {
            try keychain.remove(key)
        }
    }
}
