@testable import Auth
import Core
import Foundation
import Testing

/// A start with a session and a profile that this phone kept. The person is let in at once, and the server is asked
/// behind them.
@MainActor
struct SavedStartTests {
    private func make(profile: Result<UserProfile, any Error>, gate: AsyncGate? = nil) -> SessionViewModel {
        make(FakeAuthRepository(.init(profile: profile, saved: Fixtures.layla), profileGate: gate))
    }

    private func make(_ repository: FakeAuthRepository) -> SessionViewModel {
        SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
    }

    @Test(.timeLimit(.minutes(1)), arguments: [AppError.offline, .timeout, .serverUnavailable, .rateLimited])
    func theAppOpensWithoutTheServer(error: AppError) async {
        let model = make(profile: .failure(error))
        let running = Task { await model.run() }
        await waitUntil { model.state != .restoring || model.restoreFailure != nil }
        running.cancel()
        await running.value
        #expect(model.state == .signedIn(Fixtures.layla))
        #expect(model.restoreFailure == nil)
        // Home says itself that it shows saved data. A second message about the same thing would only be in the way.
        #expect(model.refreshFailure == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSlowServerHoldsNobodyBack() async {
        let gate = AsyncGate()
        let renamed = UserProfile(
            id: Fixtures.layla.id, email: "new@moneta.test", displayName: "Layla Farouk",
            memberSince: Fixtures.layla.memberSince
        )
        let model = make(profile: .success(renamed), gate: gate)
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        #expect(model.state == .signedIn(Fixtures.layla), "Waits for the server")
        await gate.open()
        await waitUntil { model.state == .signedIn(renamed) }
        #expect(model.state == .signedIn(renamed), "The server's answer is not used")
        running.cancel()
    }

    /// "Try again" after the Keychain could not be read. The person comes in the same way, and the server is asked too.
    @Test func tryingAgainAsksTheServerAsWell() async {
        let model = make(profile: .success(Fixtures.sam))
        await model.restore()
        #expect(model.state == .signedIn(Fixtures.sam))
    }

    @Test(.timeLimit(.minutes(1)))
    func theEndOfTheSessionIsNotHeldBackByASlowServer() async {
        let gate = AsyncGate()
        let repository = FakeAuthRepository(.init(saved: Fixtures.layla), profileGate: gate)
        let model = make(repository)
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        repository.expireSession()
        await waitUntil { !model.state.isSignedIn }
        #expect(model.state == .signedOut(.expired))
        await gate.open()
        running.cancel()
    }

    @Test(.timeLimit(.minutes(1)))
    func aSessionThatTheServerEndedStillLeadsToTheSignIn() async {
        let model = make(profile: .failure(AppError.sessionExpired))
        var ended = 0
        model.onExpired = { ended += 1 }
        let running = Task { await model.run() }
        await waitUntil { model.state == .signedOut(.expired) }
        running.cancel()
        #expect(model.state == .signedOut(.expired))
        #expect(ended == 1)
    }

    @Test(.timeLimit(.minutes(1)), arguments: [
        Result<UserProfile, AppError>.success(Fixtures.layla), .failure(.sessionExpired), .failure(.offline)
    ])
    func aLateAnswerDoesNotUndoALogOut(answer: Result<UserProfile, AppError>) async {
        let gate = AsyncGate()
        let model = make(profile: answer.mapError { $0 as any Error }, gate: gate)
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        model.loggedOut()
        await gate.open()
        running.cancel()
        await running.value
        #expect(model.state == .signedOut(.loggedOut))
    }

    /// Asking behind the person's back must not say that they stay: they may have asked to leave meanwhile.
    @Test(.timeLimit(.minutes(1)))
    func theAnswerDoesNotForgetARequestToLeave() async {
        let gate = AsyncGate()
        let model = make(profile: .success(Fixtures.sam), gate: gate)
        var stays = 0
        model.onPresent = { stays += 1 }
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        await gate.open()
        running.cancel()
        await running.value
        #expect(stays == 0)
    }
}
