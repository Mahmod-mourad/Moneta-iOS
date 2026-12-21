@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

struct KeychainTokenPersistenceTests {
    private let key = "session.tokens"
    private let pair = TokenPair(accessToken: "access-1", refreshToken: "refresh-1")

    private func make(_ keychain: InMemoryKeychain = InMemoryKeychain())
        -> (KeychainTokenPersistence, InMemoryKeychain)
    {
        (KeychainTokenPersistence(keychain: keychain), keychain)
    }

    @Test func nothingSavedMeansNoSession() throws {
        #expect(try make().0.load() == nil)
    }

    @Test func savesAndLoadsThePair() throws {
        let (persistence, _) = make()
        try persistence.save(pair)
        #expect(try persistence.load() == pair)
    }

    @Test func savingAgainReplacesThePair() throws {
        let (persistence, _) = make()
        try persistence.save(pair)
        let newer = TokenPair(accessToken: "access-2", refreshToken: "refresh-2")
        try persistence.save(newer)
        #expect(try persistence.load() == newer)
    }

    @Test func keepsBothTokensInOneVersionedItem() throws {
        let (persistence, keychain) = make()
        try persistence.save(pair)
        let raw = try #require(try keychain.data(for: key))
        let object = try #require(JSONSerialization.jsonObject(with: raw) as? [String: Any])
        #expect(object["v"] as? Int == 1)
        #expect(object["accessToken"] as? String == "access-1")
        #expect(object["refreshToken"] as? String == "refresh-1")
    }

    @Test func clearRemovesTheItem() throws {
        let (persistence, keychain) = make()
        try persistence.save(pair)
        try persistence.clear()
        #expect(try keychain.data(for: key) == nil)
        #expect(try persistence.load() == nil)
    }

    @Test(arguments: [#"{"v":2,"accessToken":"a","refreshToken":"r"}"#, "not json", "{}", ""])
    func anItemItCannotReadIsRemovedAndMeansNoSession(content: String) throws {
        let (persistence, keychain) = make()
        try keychain.set(Data(content.utf8), for: key)
        #expect(try persistence.load() == nil)
        #expect(try keychain.data(for: key) == nil)
    }

    @Test func aKeychainThatCannotBeReadIsAnErrorAndNotAnEmptySession() {
        let persistence = KeychainTokenPersistence(keychain: FailingKeychain())
        #expect(throws: KeychainError.interactionNotAllowed) { try persistence.load() }
        #expect(throws: KeychainError.interactionNotAllowed) { try persistence.save(pair) }
        #expect(throws: KeychainError.interactionNotAllowed) { try persistence.clear() }
    }
}
