import Foundation

struct MonthlySummary: Equatable, Sendable {
    let facts: [MonthlyFacts]
    /// True when only saved rows were read, so the end of the month may be missing.
    let isStale: Bool
}

struct SummarizeMonthUseCase: Sendable {
    let repository: any LedgerRepository
    var now: @Sendable () -> Date = { Date() }
    var calendar = Calendar.spending

    /// Nil when the two months could not be loaded in full.
    func execute() async throws -> MonthlySummary? {
        let resolver = PeriodResolver(now: now(), calendar: calendar)
        guard let month = resolver.range(.lastMonth),
              let start = calendar.date(byAdding: .month, value: -1, to: month.lowerBound) else { return nil }
        let ledger = try await repository.ledger(since: start)
        guard ledger.isComplete else { return nil }
        let facts = MonthlyFacts.compute(month: month, before: start ..< month.lowerBound, entries: ledger.entries)
        return MonthlySummary(facts: facts, isStale: ledger.isStale)
    }
}
