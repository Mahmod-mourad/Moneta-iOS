import Core
import Foundation
import Synchronization
import Testing
@testable import Accounts

private final class Flag: Sendable {
    private let state = Mutex(false)
    var isSet: Bool { state.withLock { $0 } }
    func set() { state.withLock { $0 = true } }
}

/// A connectivity feed that never ends by itself, like the real one. It records when the consumer
/// lets go of it, which is when the real `NWPathMonitor` would be cancelled.
private struct EndlessConnectivity: ConnectivityMonitoring {
    let started = Flag()
    let terminated = Flag()

    func updates() -> AsyncStream<Bool> {
        AsyncStream { [started, terminated] continuation in
            started.set()
            continuation.onTermination = { _ in terminated.set() }
        }
    }
}

private struct EmptyRepository: AccountsRepository {
    func cached() async -> AccountsSnapshot? { nil }
    func refresh() async throws -> AccountsSnapshot { throw AppError.offline }
}

/// The home screen listens to the network for as long as it is on screen. When the screen goes
/// away its task is cancelled. These tests make sure that really stops the listening and does not
/// keep the view model alive.
@MainActor
struct AccountsLifetimeTests {
    // The time limit turns "the watcher ignores cancellation" into a failure instead of a hang.
    @Test(.timeLimit(.minutes(1)))
    func cancellingTheWatcherStopsListeningAndReleasesTheViewModel() async {
        let connectivity = EndlessConnectivity()
        weak var released: AccountsHomeViewModel?
        var watcher: Task<Void, Never>?
        do {
            let viewModel = AccountsHomeViewModel(
                loadAccounts: LoadAccountsUseCase(repository: EmptyRepository()),
                connectivity: connectivity
            )
            released = viewModel
            watcher = Task { await viewModel.watchConnectivity() }
            for _ in 0 ..< 1000 where !connectivity.started.isSet { await Task.yield() }
            #expect(connectivity.started.isSet, "the watcher never started listening")
            watcher?.cancel()
            await watcher?.value
        }
        watcher = nil
        #expect(connectivity.terminated.isSet, "the connectivity feed was left running")
        #expect(released == nil, "something still holds the view model")
    }
}
