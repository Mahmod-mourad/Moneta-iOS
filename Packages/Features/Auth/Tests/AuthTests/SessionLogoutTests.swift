@testable import Auth
import Foundation
import Testing

@MainActor
struct SessionLogoutTests {
    private func make() -> SessionViewModel {
        let repository = FakeAuthRepository()
        return SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
    }

    @Test func loggingOutShowsSignInWithoutTheExpiredBanner() {
        let model = make()
        model.signedIn(Fixtures.layla)
        model.loggedOut()
        #expect(model.state == .signedOut(.loggedOut))
    }

    @Test func signingInAgainAfterLoggingOutWorks() {
        let model = make()
        model.signedIn(Fixtures.layla)
        model.loggedOut()
        model.signedIn(Fixtures.layla)
        #expect(model.state == .signedIn(Fixtures.layla))
    }
}
