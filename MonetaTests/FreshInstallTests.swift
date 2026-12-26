import Core
import Foundation
@testable import Moneta
import Testing

struct FreshInstallTests {
    private let folder = URL.temporaryDirectory.appending(path: "install-\(UUID().uuidString)/Moneta")

    private func start(forget: () throws -> Void = {}) -> Bool {
        var hasForgotten = false
        FreshInstall.prepare(folder: folder) {
            try forget()
            hasForgotten = true
        }
        return hasForgotten
    }

    @Test func onlyTheFirstStartForgetsTheLastInstall() {
        #expect(start())
        #expect(!start())
    }

    /// The versions before this one did not look, so an update must not sign anyone out.
    @Test func anUpdateKeepsTheSession() throws {
        _ = try UserStorage(root: folder.appending(path: "Users")).directory(for: "u_1001")
        #expect(!start())
    }

    @Test func aLogOutDoesNotLookLikeANewInstall() throws {
        let storage = UserStorage(root: folder.appending(path: "Users"))
        _ = try storage.directory(for: "u_1001")
        try storage.removeAll()
        #expect(!start())
    }

    @Test func itIsTriedAgainWhenTheKeychainFailed() {
        #expect(!start { throw KeychainError.interactionNotAllowed })
        #expect(start())
    }
}
