import Core
import Foundation
import Testing
@testable import Insights

private struct MonthsLedger: LedgerRepository {
    var isComplete = true
    var extra: [LedgerEntry] = []
    func ledger(since date: Date) async throws -> Ledger {
        let rows = [
            entry("1", "2026-11-02", "-30.00"), entry("2", "2026-11-03", "-70.00", "Rent"),
            entry("3", "2026-10-03", "-40.00")
        ]
        return Ledger(entries: rows + extra, isComplete: isComplete, isStale: false)
    }
    func accounts() async throws -> [LedgerAccount] { [] }
}

struct MonthlySummaryTests {
    private func summary(_ ledger: MonthsLedger = .init()) async throws -> MonthlySummary? {
        var useCase = SummarizeMonthUseCase(repository: ledger)
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute()
    }

    @Test func computesTheMonthTheOneBeforeAndTheTopCategories() async throws {
        let facts = try await summary()?.facts.first
        #expect(facts?.total == Money(minorUnits: 10_000, currency: .eur))
        #expect(facts?.previous == Money(minorUnits: 4_000, currency: .eur))
        #expect(facts?.change == .more)
        #expect(facts?.top.map(\.name) == ["Rent", "Dining"])
    }

    @Test func keepsCurrenciesApart() async throws {
        let two = MonthsLedger(extra: [entry("4", "2026-11-04", "-1.00", currency: .usd)])
        let facts = try await summary(two)?.facts
        #expect(facts?.map(\.total.currency) == [.eur, .usd])
        #expect(facts?.last?.change == .unknown)
    }

    @Test func showsNothingWhenTheMonthsAreNotComplete() async throws {
        #expect(try await summary(MonthsLedger(isComplete: false)) == nil)
    }
}
