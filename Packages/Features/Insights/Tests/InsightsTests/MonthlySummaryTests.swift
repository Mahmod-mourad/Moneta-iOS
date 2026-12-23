import Core
import Foundation
import Testing
@testable import Insights

private struct MonthsLedger: LedgerRepository {
    var isComplete = true
    var isStale = false
    var extra: [LedgerEntry] = []
    func ledger(since date: Date) async throws -> Ledger {
        let rows = [
            entry("1", "2026-11-02", "-30.00"), entry("2", "2026-11-03", "-70.00", "Rent"),
            entry("3", "2026-10-03", "-40.00")
        ]
        return Ledger(entries: rows + extra, isComplete: isComplete, isStale: isStale)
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

    @Test func saysWhenOnlySavedRowsWereRead() async throws {
        #expect(try await summary(MonthsLedger(isStale: true))?.isStale == true)
        #expect(try await summary()?.isStale == false)
    }

    /// An income row can be negative (a correction). Its category must not bring in the salary.
    @Test func theTopCategoriesNeverExceedTheTotal() async throws {
        let income = [entry("5", "2026-11-05", "3120.00", "Income"), entry("6", "2026-11-06", "-5.00", "Income")]
        let facts = try await summary(MonthsLedger(extra: income))?.facts.first
        #expect(facts?.total == Money(minorUnits: 10_500, currency: .eur))
        #expect(facts?.top.last == .init(name: "Income", amount: Money(minorUnits: 500, currency: .eur)))
    }

    @Test func showsNothingWhenTheMonthsAreNotComplete() async throws {
        #expect(try await summary(MonthsLedger(isComplete: false)) == nil)
    }
}
