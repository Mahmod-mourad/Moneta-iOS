@testable import Auth
import Core
import Foundation
import Testing

@MainActor
struct SessionViewModelTests {
    private let sam = UserProfile(
        id: "u_1002", email: "sam@moneta.test", displayName: "Sam Weber",
        memberSince: Date(timeIntervalSince1970: 1_722_556_800)
    )

    private func make(_ repository: FakeAuthRepository) -> SessionViewModel {
        SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
    }

    // MARK: Launch

    @Test func startsByCheckingTheSession() {
        #expect(make(FakeAuthRepository()).state == .restoring)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSavedSessionSignsTheUserIn() async {
        let model = make(FakeAuthRepository())
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        running.cancel()
        #expect(model.state == .signedIn(Fixtures.layla))
    }

    @Test(.timeLimit(.minutes(1)))
    func noSavedSessionShowsSignIn() async {
        let model = make(FakeAuthRepository(.init(hasSession: .success(false))))
        var told = 0
        model.onNoSession = { told += 1 }
        let running = Task { await model.run() }
        await waitUntil { model.state == .signedOut(.noSession) }
        running.cancel()
        #expect(told == 1)
        #expect(model.state == .signedOut(.noSession))
    }

    @Test(.timeLimit(.minutes(1)))
    func aSessionTheServerEndedShowsTheReason() async {
        let model = make(FakeAuthRepository(.init(profile: .failure(AppError.sessionExpired))))
        let running = Task { await model.run() }
        await waitUntil { model.state == .signedOut(.expired) }
        running.cancel()
        #expect(model.state == .signedOut(.expired))
    }

    @Test(.timeLimit(.minutes(1)))
    func networkTroubleAtLaunchWaitsForARetryAndKeepsTheSession() async {
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.offline)))
        let model = make(repository)
        let running = Task { await model.run() }
        await waitUntil { model.restoreFailure != nil }
        running.cancel()
        #expect(model.restoreFailure == .offline)
        #expect(model.state == .restoring)
        #expect(!repository.calls.contains("clearSession"))
    }

    @Test(.timeLimit(.minutes(1)))
    func retryingAfterNetworkTroubleCanSignIn() async {
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.offline)))
        let model = make(repository)
        await model.restore()
        #expect(model.restoreFailure == .offline)
        let healthy = FakeAuthRepository()
        let retry = make(healthy)
        await retry.restore()
        #expect(retry.restoreFailure == nil)
        #expect(retry.state == .signedIn(Fixtures.layla))
    }

    // MARK: While running

    @Test(.timeLimit(.minutes(1)))
    func whenTheServerEndsTheSessionTheUserIsSentToSignIn() async {
        let repository = FakeAuthRepository()
        let model = make(repository)
        let running = Task { await model.run() }
        await waitUntil { model.state.isSignedIn }
        repository.expireSession()
        await waitUntil { model.state == .signedOut(.expired) }
        running.cancel()
        #expect(model.state == .signedOut(.expired))
    }

    @Test func signingInMovesToTheProfile() {
        let model = make(FakeAuthRepository())
        model.signedIn(Fixtures.layla)
        #expect(model.state == .signedIn(Fixtures.layla))
    }

    // MARK: Refreshing the profile

    @Test func refreshingReplacesTheProfile() async {
        let model = make(FakeAuthRepository(.init(profile: .success(sam))))
        model.signedIn(Fixtures.layla)
        await model.refreshProfile()
        #expect(model.state == .signedIn(sam))
    }

    @Test func refreshingWithAnEndedSessionSendsTheUserToSignIn() async {
        let model = make(FakeAuthRepository(.init(profile: .failure(AppError.sessionExpired))))
        model.signedIn(Fixtures.layla)
        var expiries = 0
        model.onExpired = { expiries += 1 }
        await model.refreshProfile()
        #expect(model.state == .signedOut(.expired))
        #expect(expiries == 1, "The app was not told, so it goes on sending")
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable])
    func refreshingOfflineKeepsTheUserSignedIn(error: AppError) async {
        let model = make(FakeAuthRepository(.init(profile: .failure(error))))
        model.signedIn(Fixtures.layla)
        await model.refreshProfile()
        #expect(model.state == .signedIn(Fixtures.layla))
    }
}
