@testable import Auth
import Core
import Foundation
import Testing

struct KeychainAppLockRepositoryTests {
    @Test func theLockIsOffUntilSomeoneTurnsItOn() throws {
        #expect(try KeychainAppLockRepository(keychain: InMemoryKeychain()).isEnabled() == false)
    }

    @Test func remembersTurningItOnAndOff() throws {
        let repository = KeychainAppLockRepository(keychain: InMemoryKeychain())
        try repository.setEnabled(true)
        #expect(try repository.isEnabled())
        try repository.setEnabled(false)
        #expect(try repository.isEnabled() == false)
    }

    @Test func turningItOffRemovesTheItem() throws {
        let keychain = InMemoryKeychain()
        let repository = KeychainAppLockRepository(keychain: keychain)
        try repository.setEnabled(true)
        try repository.setEnabled(false)
        #expect(try keychain.data(for: "applock.enabled") == nil)
    }

    @Test(arguments: ["1", "0", "garbage", ""])
    func anyItemMeansOnSoAnUnexpectedValueCannotSwitchTheLockOff(content: String) throws {
        let keychain = InMemoryKeychain()
        try keychain.set(Data(content.utf8), for: "applock.enabled")
        #expect(try KeychainAppLockRepository(keychain: keychain).isEnabled())
    }

    @Test func aKeychainThatCannotBeReadIsAnError() {
        let repository = KeychainAppLockRepository(keychain: FailingKeychain())
        #expect(throws: KeychainError.interactionNotAllowed) { try repository.isEnabled() }
        #expect(throws: KeychainError.interactionNotAllowed) { try repository.setEnabled(true) }
    }
}
