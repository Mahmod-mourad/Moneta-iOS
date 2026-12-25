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

    /// Says each of its values once, in order.
    private struct Network: ConnectivityMonitoring {
        let values: [Bool]
        func updates() -> AsyncStream<Bool> {
            AsyncStream { continuation in
                for value in values { continuation.yield(value) }
                continuation.finish()
            }
        }
    }

    private struct Reader: SyncParticipant {
        let collection = "notes"
        let reads: Reads
        func pull() async throws { await reads.add() }
        func push(_ operation: SyncOperation) async throws -> SyncPushResult { .sent }
    }

    private actor Reads {
        private(set) var count = 0
        func add() { count += 1 }
    }

    private let sync = SyncEngine(url: nil)

    /// The first value only says how things are.
    @Test(arguments: [([true, false, true], 1), ([true], 0), ([false], 0), ([false, true], 1), ([true, true], 0)])
    func aSyncStartsWhenTheNetworkComesBack(values: [Bool], runs: Int) async {
        let reads = Reads()
        sync.register(Reader(reads: reads))
        await SyncTriggers(sync: sync, connectivity: Network(values: values)).watchConnectivity()
        #expect(await reads.count == runs)
    }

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
