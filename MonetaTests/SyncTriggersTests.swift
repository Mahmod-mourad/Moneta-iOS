import Core
import Foundation
import Sync
import Testing
@testable import Moneta

@MainActor
struct SyncTriggersTests {
    private final class Counter { var value = 0 }

    private struct Online: ConnectivityMonitoring {
        func updates() -> AsyncStream<Bool> { AsyncStream { $0.yield(true) } }
    }

    private let sync = SyncEngine(url: nil)

    /// Alerts and widgets depend on it: a new category moves money from one budget to another.
    @Test(.timeLimit(.minutes(1))) func everyRunIsFollowedByOneCheck() async throws {
        let checks = Counter()
        let triggers = SyncTriggers(sync: sync, connectivity: Online())
        let watching = Task { await triggers.syncAndWatch { checks.value += 1 } }
        while checks.value < 1 { await Task.yield() }
        try await sync.add([SyncEdit(collection: "notes", documentID: "tx_1", payload: Data())])
        while checks.value < 2 { await Task.yield() }
        await sync.sync()
        while checks.value < 3 { await Task.yield() }
        watching.cancel()
        await watching.value
        #expect(checks.value == 3)
    }
}
