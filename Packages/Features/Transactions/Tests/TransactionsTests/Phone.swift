import Foundation
import Sync
@testable import Transactions

/// One phone against the fake server, through the real store, queue and engine.
struct Phone {
    let sync: SyncEngine
    let transactions: CachedTransactionsRepository
    var notes: SyncedAnnotationsRepository { transactions.annotations }

    func write(_ id: String, _ change: (inout Annotation) -> Void) async throws {
        let opened = try await notes.current(for: id)
        var annotation = opened
        change(&annotation)
        try await EditAnnotationUseCase(repository: notes).execute(annotation, from: opened, for: id)
    }

    func row(_ id: String) async -> Transaction? {
        await transactions.cached().rows.first { $0.id == id }
    }

    /// Started again with the same folder, it is the app after a relaunch.
    static func launch(_ bank: FakeBank, _ folder: URL) async throws -> Phone {
        bank.set([100, 90], for: "a")
        let sync = SyncEngine(url: folder.appending(path: "queue.store"))
        let transactions = CachedTransactionsRepository(
            client: bank.client, storeURL: folder.appending(path: "t.store"), sync: sync
        )
        _ = try? await transactions.refresh(accountIDs: ["a"])
        return Phone(sync: sync, transactions: transactions)
    }
}
