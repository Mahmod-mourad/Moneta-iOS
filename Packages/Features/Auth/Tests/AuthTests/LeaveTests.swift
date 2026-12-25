@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

/// A person asked for their data to be gone. The answer of the server is lost, or the app is stopped in between.
@MainActor
struct LeaveTests {
    private let keychain = InMemoryKeychain()
    private let bank = FakeBank()

    private var isLockOn: Bool { get throws { try KeychainAppLockRepository(keychain: keychain).isEnabled() } }

    private func module(onLogout: @escaping @MainActor () -> Void) -> AuthModule {
        let module = AuthModule(configuration: AuthConfiguration(
            baseURL: URL(filePath: "/"), keychain: keychain, transport: bank, deviceOwner: FakeDeviceOwner()
        ))
        module.onLogout(onLogout)
        return module
    }

    private func signIn(to module: AuthModule) async throws {
        module.login.email = "demo@moneta.test"
        module.login.password = "moneta-demo-pass"
        await module.login.submit()
        try #require(module.session.state.isSignedIn)
        try KeychainAppLockRepository(keychain: keychain).setEnabled(true)
    }

    private func delete(in module: AuthModule) async {
        module.deletion.password = "secret"
        await module.deletion.submit()
    }

    /// The server deleted the account, and then does not know the session.
    private func loseTheAnswer(in module: AuthModule) async {
        bank.update { $0.networkError = URLError(.networkConnectionLost) }
        await delete(in: module)
        bank.update { config in
            config.networkError = nil
            config.meStatus = 401
            config.refreshStatus = 401
        }
    }

    @Test func aDeletionWhoseAnswerWasLostIsFinishedWhenTheSessionEnds() async throws {
        var removals = 0
        let module = module { removals += 1 }
        try await signIn(to: module)
        await loseTheAnswer(in: module)
        #expect(removals == 0, "Nothing was confirmed")
        #expect(try isLockOn)
        await module.refreshProfile()
        #expect(module.session.state == .signedOut(.expired))
        #expect(removals == 1)
        #expect(try !isLockOn)
        module.session.expired()
        #expect(removals == 1, "It is finished once")
    }

    @Test func itIsAlsoFinishedAtTheNextStart() async throws {
        let first = module {}
        try await signIn(to: first)
        await loseTheAnswer(in: first)
        var removals = 0
        let second = module { removals += 1 }
        await second.session.restore()
        #expect(second.session.state == .signedOut(.expired))
        #expect(removals == 1)
        #expect(try !isLockOn)
    }

    /// The account may be gone. Without a connection nobody can say, so the saved data is not shown.
    @Test func afterALostDeletionTheNextStartWaitsForTheServer() async throws {
        let first = module {}
        try await signIn(to: first)
        await loseTheAnswer(in: first)
        bank.update { $0.networkError = URLError(.notConnectedToInternet) }
        let second = module {}
        await second.session.restore()
        #expect(second.session.state == .restoring)
        #expect(second.session.restoreFailure == .offline)
    }

    /// The account exists, so a session that ends later is an ordinary one, and the cache stays.
    @Test(arguments: [true, false]) func aDeletionThatDidNotHappenIsForgotten(refused: Bool) async throws {
        var removals = 0
        let first = module { removals += 1 }
        try await signIn(to: first)
        bank.update { refused ? ($0.deleteStatus = 403) : ($0.networkError = URLError(.notConnectedToInternet)) }
        await delete(in: first)
        bank.update { $0.networkError = nil }
        let second = module { removals += 1 }
        if !refused { await second.session.restore() }
        second.session.expired()
        #expect(removals == 0)
        #expect(try isLockOn)
    }

    /// The session was gone from the Keychain, and the app was stopped before anything else was.
    @Test func aLogOutThatWasInterruptedIsFinishedAtTheNextStart() async throws {
        try KeychainLeaveNoteRepository(keychain: keychain).save(.logOut)
        try KeychainAppLockRepository(keychain: keychain).setEnabled(true)
        var removals = 0
        let module = module { removals += 1 }
        await module.session.restore()
        #expect(removals == 1)
        #expect(try isLockOn, "A log out keeps the setting")
    }

    @Test func aFinishedLogOutLeavesNoNote() async throws {
        var removals = 0
        let module = module { removals += 1 }
        try await signIn(to: module)
        await module.account.logOut()
        #expect(removals == 1)
        #expect(try KeychainLeaveNoteRepository(keychain: keychain).request() == nil)
        await self.module { removals += 1 }.session.restore()
        #expect(removals == 1)
    }

    @Test func aLogOutThatFailedIsNotRemembered() async throws {
        let notes = KeychainLeaveNoteRepository(keychain: keychain)
        let useCase = LogoutUseCase(
            repository: FakeAuthRepository(.init(clear: .failure(FakeStorageFailure()))),
            leave: LeaveUseCase(notes: notes, lock: FakeAppLockRepository())
        )
        #expect(try await useCase.execute() == .failed(.unknown))
        #expect(try notes.request() == nil)
    }
}
