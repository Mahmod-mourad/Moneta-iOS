import Foundation
import Testing
@testable import Transactions

struct HistorySinceTests {
    let bank = FakeBank(pageSize: 2)

    private var useCase: HistorySinceUseCase {
        HistorySinceUseCase(
            repository: CachedTransactionsRepository(client: bank.client, storeURL: nil),
            accounts: { [FeedAccount(id: "a", name: "A")] }
        )
    }

    private func date(_ minute: Int) -> Date { Date(timeIntervalSince1970: Double(minute) * 60) }

    @Test func loadsOlderPagesUntilTheDateIsCovered() async throws {
        bank.set([100, 90, 80, 70, 60], for: "a")
        let history = try await useCase.execute(date(65))
        #expect(history.isComplete)
        #expect(!history.isStale)
        #expect(history.rows.contains { $0.id == "a-70" })
    }

    @Test func saysIncompleteWhenItStopsBeforeTheDate() async throws {
        bank.set(Array(1...2000), for: "a")
        var limited = useCase
        limited.mostPages = 0
        let history = try await limited.execute(date(1))
        #expect(!history.isComplete)
    }

    /// A skipped row is money that a total would miss.
    @Test func aRowItCannotReadMakesOnlyThePeriodsThatReachItIncomplete() async throws {
        bank.set([100, 90, 80, 70, 60], for: "a")
        bank.corrupt([80], for: "a", currency: "GBP")
        let useCase = useCase
        #expect(try await useCase.execute(date(75)).isComplete == false)
        #expect(try await useCase.execute(date(85)).isComplete)
        // Still known after the first page is fetched again.
        #expect(try await useCase.execute(date(75)).isComplete == false)
    }

    @Test func savedRowsAreUsedAndMarkedWhenTheServerIsDown() async throws {
        bank.set([100, 90], for: "a")
        let useCase = useCase
        _ = try await useCase.execute(date(0))
        bank.fail(.notConnectedToInternet)
        let history = try await useCase.execute(date(0))
        #expect(history.isStale)
        #expect(history.rows.count == 2)
    }

    @Test func failsWhenTheServerIsDownAndNothingIsSaved() async {
        bank.fail(.notConnectedToInternet)
        await #expect(throws: (any Error).self) { try await useCase.execute(date(0)) }
    }
}
