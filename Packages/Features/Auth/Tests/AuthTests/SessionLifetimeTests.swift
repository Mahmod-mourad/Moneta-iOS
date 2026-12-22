import Foundation
import Testing
@testable import Auth

/// The root view listens for the server ending the session for as long as the app is open. When
/// that task is cancelled, the listening must stop and the view model must not stay alive.
@MainActor
struct SessionLifetimeTests {
    @Test(.timeLimit(.minutes(1)))
    func cancellingTheWatcherReleasesTheViewModel() async {
        let repository = FakeAuthRepository()
        weak var released: SessionViewModel?
        var watcher: Task<Void, Never>?
        do {
            let viewModel = SessionViewModel(
                restore: RestoreSessionUseCase(repository: repository),
                observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
                loadProfile: LoadProfileUseCase(repository: repository)
            )
            released = viewModel
            watcher = Task { await viewModel.run() }
            for _ in 0 ..< 1000 where !viewModel.state.isSignedIn { await Task.yield() }
            #expect(viewModel.state.isSignedIn, "the session check never finished")
            watcher?.cancel()
            await watcher?.value
        }
        watcher = nil
        #expect(released == nil, "something still holds the view model")
    }
}
