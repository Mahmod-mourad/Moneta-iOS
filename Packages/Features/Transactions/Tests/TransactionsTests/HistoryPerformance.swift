import Foundation
import Testing
@testable import Transactions

/// A measurement, run by hand with `TEST_RUNNER_HISTORY_PERF=1`: how long the app itself needs to page in a long
/// history. The bank answers at once, so the network is not in the numbers.
@Suite(.serialized, .enabled(if: ProcessInfo.processInfo.environment["HISTORY_PERF"] != nil))
struct HistoryPerformance {
    private func measure(
        _ name: String, rows: Int, _ work: (CachedTransactionsRepository) async throws -> Int
    ) async throws {
        var times: [Double] = []
        for _ in 0..<3 {
            let folder = URL.temporaryDirectory.appending(path: "history-\(UUID().uuidString)")
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            defer { try? FileManager.default.removeItem(at: folder) }
            let bank = FakeBank(pageSize: 100)
            bank.set(Array(1...rows), for: "a")
            let url = folder.appending(path: "t.store")
            let repository = CachedTransactionsRepository(client: bank.client, storeURL: url)
            let start = ContinuousClock.now
            #expect(try await work(repository) == rows)
            times.append((ContinuousClock.now - start) / .seconds(1))
        }
        let text = times.sorted().map { $0.formatted(.number.precision(.fractionLength(2))) }.joined(separator: " / ")
        print("PERF \(name) \(rows) rows: \(text) s")
    }

    @Test(arguments: [1000, 2500, 5000])
    func report(rows: Int) async throws {
        let accounts: AccountsProvider = { [FeedAccount(id: "a", name: "A")] }
        try await measure("pages only", rows: rows) { repository in
            _ = try await repository.refresh(accountIDs: ["a"])
            while try await repository.backfill().hasMore {}
            return await repository.cached().rows.count
        }
        try await measure("history for a question", rows: rows) { repository in
            try await HistorySinceUseCase(repository: repository, accounts: accounts).execute(.distantPast).rows.count
        }
        try await measure("history for the list", rows: rows) { repository in
            _ = try await repository.refresh(accountIDs: ["a"])
            var last = 0
            for try await next in LoadHistoryUseCase(repository: repository).execute() { last = next.rows.count }
            return last
        }
    }
}
