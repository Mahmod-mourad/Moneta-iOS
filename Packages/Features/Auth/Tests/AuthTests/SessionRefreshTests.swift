@testable import Auth
import Core
import Foundation
import Testing

/// What pull to refresh leaves behind.
@MainActor
struct SessionRefreshTests {
    private func signedIn(profile: Result<UserProfile, any Error>) -> SessionViewModel {
        let repository = FakeAuthRepository(.init(profile: profile))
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

    @Test func loggingOutForgetsTheMessage() async {
        let model = signedIn(profile: .failure(AppError.offline))
        await model.refreshProfile()
        model.loggedOut()
        #expect(model.refreshFailure == nil)
    }
}
