import Foundation
import Security

/// Stores values as generic-password items in the system Keychain.
///
/// Every item is readable after the first unlock since restart, stays on this device, and is
/// never synced to iCloud. See ADR 006 for why. Values are stored under one `service`, so two
/// services never see each other's keys.
public struct SystemKeychain: KeychainStoring {
    private let service: String

    /// - Parameter service: A name that groups this app's items, for example `com.moneta.app.session`.
    public init(service: String) {
        self.service = service
    }

    public func data(for key: String) throws -> Data? {
        var query = identity(of: key)
        query[kSecReturnData] = true
        query[kSecMatchLimit] = kSecMatchLimitOne

        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        switch status {
        case errSecSuccess: return result as? Data
        case errSecItemNotFound: return nil
        default: throw KeychainError(status: status)
        }
    }

    /// Updates the item in place, and adds it when it does not exist yet. It never deletes first,
    /// so there is no moment with no value. If another writer adds the item between our update
    /// and our add, the add reports a duplicate and we update again.
    public func set(_ data: Data, for key: String) throws {
        let query = identity(of: key)
        let attributes: [CFString: Any] = [
            kSecValueData: data,
            kSecAttrAccessible: kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        ]

        var status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(query.merging(attributes) { _, new in new } as CFDictionary, nil)
            if status == errSecDuplicateItem {
                status = SecItemUpdate(query as CFDictionary, attributes as CFDictionary)
            }
        }
        guard status == errSecSuccess else { throw KeychainError(status: status) }
    }

    public func remove(_ key: String) throws {
        try delete(identity(of: key))
    }

    /// Removes everything that was ever saved under this service.
    public func removeAll() throws {
        try delete(everyItem)
    }

    /// The attributes that pick out one item.
    private func identity(of key: String) -> [CFString: Any] {
        everyItem.merging([kSecAttrAccount: key]) { _, new in new }
    }

    /// The attributes that all items of this service have, and no others.
    private var everyItem: [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrSynchronizable: false,
            // Needed on macOS so `kSecAttrAccessible` applies and tests behave like iOS. iOS ignores it.
            kSecUseDataProtectionKeychain: true
        ]
    }

    private func delete(_ query: [CFString: Any]) throws {
        let status = SecItemDelete(query as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError(status: status)
        }
    }
}

private extension KeychainError {
    init(status: OSStatus) {
        self = status == errSecInteractionNotAllowed ? .interactionNotAllowed : .unexpectedStatus(status)
    }
}
