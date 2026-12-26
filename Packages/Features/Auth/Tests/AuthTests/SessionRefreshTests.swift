@testable import Auth
import Core
import Foundation
import Testing

/// What pull to refresh leaves behind.
@MainActor
struct SessionRefreshTests {
    private func signedIn(profile: Result<UserProfile, any Error>, gate: AsyncGate? = nil) -> SessionViewModel {
        let repository = FakeAuthRepository(.init(profile: profile), profileGate: gate)
        let model = SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
        model.signedIn(Fixtures.layla)
        return model
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .rateLimited, .unknown])
    func aFailureKeepsTheProfileAndIsShown(error: AppError) async {
        let model = signedIn(profile: .failure(error))
        await model.refreshProfile()
        #expect(model.state == .signedIn(Fixtures.layla))
        #expect(model.refreshFailure == error)
    }

    @Test func aSuccessLeavesNoMessage() async {
        let model = signedIn(profile: .success(Fixtures.layla))
        await model.refreshProfile()
        #expect(model.refreshFailure == nil)
    }

    @Test func anEndedSessionShowsSignInAndNoRefreshMessage() async {
        let model = signedIn(profile: .failure(AppError.sessionExpired))
        await model.refreshProfile()
        #expect(model.state == .signedOut(.expired))
        #expect(model.refreshFailure == nil)
    }

    /// Pulled to refresh, and logged out before the server answered.
    @Test(.timeLimit(.minutes(1)), arguments: [
        Result<UserProfile, AppError>.success(Fixtures.layla), .failure(.sessionExpired)
    ])
    func aLateAnswerDoesNotUndoALogOut(answer: Result<UserProfile, AppError>) async {
        let gate = AsyncGate()
        let model = signedIn(profile: answer.mapError { $0 as any Error }, gate: gate)
        let refresh = Task { await model.refreshProfile() }
        await Task.yield()
        model.loggedOut()
        await gate.open()
        await refresh.value
        #expect(model.state == .signedOut(.loggedOut))
    }

    @Test func loggingOutForgetsTheMessage() async {
        let model = signedIn(profile: .failure(AppError.offline))
        await model.refreshProfile()
        model.loggedOut()
        #expect(model.refreshFailure == nil)
    }
}
