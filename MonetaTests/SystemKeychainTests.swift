import Core
import Foundation
import Security
import Testing

/// These talk to the real Keychain, so they live in the hosted test target. Run from the Core
/// package alone on the iOS simulator, the same calls fail with -34018 (missing entitlement),
/// because a package test bundle has no host app. Each test gets its own service name
/// and removes what it wrote. The contract is shared with `CoreTests` (see `project.yml`).
struct SystemKeychainTests {
    private static func makeService() -> String { "com.moneta.tests.\(UUID().uuidString)" }

    @Test func missingKeyReadsAsNil() throws {
        try KeychainContract.missingKeyReadsAsNil(SystemKeychain(service: Self.makeService()))
    }

    @Test func roundTrip() throws {
        let store = SystemKeychain(service: Self.makeService())
        defer { try? store.remove("session") }
        try KeychainContract.roundTrip(store)
    }

    @Test func writingAgainReplacesTheValue() throws {
        let store = SystemKeychain(service: Self.makeService())
        defer { try? store.remove("session") }
        try KeychainContract.writingAgainReplacesTheValue(store)
    }

    @Test func removeDeletesTheValue() throws {
        try KeychainContract.removeDeletesTheValue(SystemKeychain(service: Self.makeService()))
    }

    @Test func removingAMissingKeyIsNotAnError() throws {
        try KeychainContract.removingAMissingKeyIsNotAnError(SystemKeychain(service: Self.makeService()))
    }

    @Test func keysAreIndependent() throws {
        let store = SystemKeychain(service: Self.makeService())
        defer { try? store.remove("two") }
        try KeychainContract.keysAreIndependent(store)
    }

    @Test func largeValuesSurvive() throws {
        let store = SystemKeychain(service: Self.makeService())
        defer { try? store.remove("blob") }
        try KeychainContract.largeValuesSurvive(store)
    }

    @Test func concurrentWritesAllSucceed() async throws {
        let store = SystemKeychain(service: Self.makeService())
        defer { try? store.remove("race") }
        try await KeychainContract.concurrentWritesAllSucceed(store)
    }

    @Test func twoServicesDoNotShareKeys() throws {
        let first = SystemKeychain(service: Self.makeService())
        let second = SystemKeychain(service: Self.makeService())
        defer { try? first.remove("session"); try? second.remove("session") }
        try first.set(Data("one".utf8), for: "session")
        try second.set(Data("two".utf8), for: "session")
        #expect(try first.data(for: "session") == Data("one".utf8))
        #expect(try second.data(for: "session") == Data("two".utf8))
    }

    /// ADR 006: readable after first unlock, never leaves the device, never synced.
    @Test func storedItemHasTheDocumentedProtection() throws {
        let service = Self.makeService()
        let store = SystemKeychain(service: service)
        defer { try? store.remove("session") }
        try store.set(Data("x".utf8), for: "session")

        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "session",
            kSecAttrSynchronizable as String: kSecAttrSynchronizableAny,
            kSecReturnAttributes as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]
        var result: CFTypeRef?
        #expect(SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess)
        let attributes = try #require(result as? [String: Any])

        let accessible = attributes[kSecAttrAccessible as String] as? String
        #expect(accessible == kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly as String)
        let synchronizable = attributes[kSecAttrSynchronizable as String] as? Bool
        #expect(synchronizable == nil || synchronizable == false)
    }
}
