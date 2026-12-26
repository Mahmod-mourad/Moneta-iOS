import Core
import Foundation
@testable import Reports
import Synchronization
import Testing

/// The app's side: the rows, and how often they were asked for.
private final class FakeSource: Sendable {
    struct State {
        var rows = ReportRows(entries: [], isComplete: true, isStale: false)
        var asked: [Date] = []
        var isHeld = false
        var fails = false
    }

    let state = Mutex(State())
    var asked: [Date] { state.withLock { $0.asked } }

    func set(_ entries: [ReportEntry], isComplete: Bool = true) {
        state.withLock { $0.rows = ReportRows(entries: entries, isComplete: isComplete, isStale: false) }
    }

    func read(_ since: Date) async throws -> ReportRows {
        let rows = try state.withLock { state in
            state.asked.append(since)
            if state.fails { throw AppError.offline }
            return state.rows
        }
        while state.withLock({ $0.isHeld }) { await Task.yield() }
        return rows
    }
}

private final class HeldBudgets: Sendable {
    private let state = Mutex((isAsked: false, isOpen: false))
    var isAsked: Bool { state.withLock { $0.isAsked } }
    func open() { state.withLock { $0.isOpen = true } }
    func wait() async {
        state.withLock { $0.isAsked = true }
        while !state.withLock({ $0.isOpen }) { await Task.yield() }
    }
}

struct LoadReportTests {
    private let source = FakeSource()
    private let calendar = Fixtures.cairo
    private let now = Fixtures.date("2026-12-24 12:00")
    private let budget = ReportBudget(
        category: "Dining", limit: Fixtures.eur("10"), spent: Fixtures.eur("5"), percent: 50
    )

    private func useCase(budgets: ReportBudgetsSource? = nil) -> LoadReportUseCase {
        let (source, budget) = (source, budget)
        return LoadReportUseCase(
            rows: source.read, budgets: budgets ?? { _ in ReportBudgets(items: [budget], isStale: false) }
        )
    }

    private func period(_ length: PeriodLength, _ day: String = "2026-12-24") -> ReportPeriod {
        ReportPeriod(length, containing: Fixtures.date(day), calendar: calendar)
    }

    @Test func aPeriodThatWasShownIsNotBuiltAgain() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")])
        let load = useCase()
        let first = try await load.execute(period(.month), now: now, calendar: calendar)
        source.set([])
        #expect(try await load.execute(period(.month), now: now, calendar: calendar) == first)
        #expect(source.asked.count == 1)
    }

    @Test func theRowsAreReadAgainOnlyForAnEarlierStart() async throws {
        let load = useCase()
        _ = try await load.execute(period(.month), now: now, calendar: calendar)
        _ = try await load.execute(period(.week), now: now, calendar: calendar)
        #expect(source.asked.count == 1)
        _ = try await load.execute(period(.year), now: now, calendar: calendar)
        #expect(source.asked.last == Fixtures.date("2025-01-01"))
        _ = try await load.execute(period(.quarter), now: now, calendar: calendar)
        #expect(source.asked.count == 2)
    }

    @Test func afterAChangeTheNumbersAreNew() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")])
        let load = useCase()
        _ = try await load.execute(period(.month), now: now, calendar: calendar)
        source.set([Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-12-03", "-6")])
        await load.invalidate()
        let new = try await load.execute(period(.month), now: now, calendar: calendar)
        #expect(new.reports.first?.spending == Fixtures.eur("11"))
    }

    /// The data changes while the old rows are on their way.
    @Test func anAnswerFromBeforeAChangeIsNotKept() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")])
        source.state.withLock { $0.isHeld = true }
        let load = useCase()
        let (month, now, calendar) = (period(.month), now, calendar)
        let old = Task { try await load.execute(month, now: now, calendar: calendar) }
        while source.asked.isEmpty { await Task.yield() }
        source.set([Fixtures.entry("2026-12-02", "-7")])
        await load.invalidate()
        source.state.withLock { $0.isHeld = false }
        _ = try await old.value
        let new = try await load.execute(month, now: now, calendar: calendar)
        #expect(new.reports.first?.spending == Fixtures.eur("7"))
    }

    @Test func theNextDayIsBuiltAgain() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")])
        let load = useCase()
        let today = try await load.execute(period(.month), now: now, calendar: calendar)
        let later = Fixtures.date("2026-12-25 08:00")
        let tomorrow = try await load.execute(period(.month), now: later, calendar: calendar)
        #expect(today.reports.first?.days.count == 24)
        #expect(tomorrow.reports.first?.days.count == 25)
    }

    @Test func missingRowsGiveNoNumbersAtAll() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")], isComplete: false)
        let result = try await useCase().execute(period(.month), now: now, calendar: calendar)
        #expect(!result.isComplete)
        #expect(result.reports.isEmpty)
        #expect(result.budgets == nil)
        #expect(result.entries.isEmpty)
    }

    @Test func aFailedReadIsNotRemembered() async throws {
        source.state.withLock { $0.fails = true }
        let load = useCase()
        await #expect(throws: AppError.offline) {
            try await load.execute(period(.month), now: now, calendar: calendar)
        }
        source.state.withLock { $0.fails = false }
        #expect(try await load.execute(period(.month), now: now, calendar: calendar).isComplete)
    }

    @Test func budgetsBelongToMonthsAndTheirFailureDoesNotHideTheRest() async throws {
        let load = useCase()
        #expect(try await load.execute(period(.month), now: now, calendar: calendar).budgets == [budget])
        #expect(try await load.execute(period(.week), now: now, calendar: calendar).budgets == nil)
        let broken = useCase { _ in throw AppError.unknown }
        #expect(try await broken.execute(period(.month), now: now, calendar: calendar).budgets == nil)
    }

    @Test func theTableHasEveryRowOfThePeriodAlsoTransfers() async throws {
        source.set([
            Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-12-03", "-9", "Transfer"),
            Fixtures.entry("2026-12-04", "-9", currency: .egp), Fixtures.entry("2026-11-30", "-1")
        ])
        #expect(try await useCase().execute(period(.month), now: now, calendar: calendar).entries.count == 3)
    }

    /// A payment came in, and only the year needed rows from further back.
    @Test func aPeriodShownBeforeGetsThePaymentThatALongerOneFound() async throws {
        source.set([Fixtures.entry("2026-12-02", "-5")])
        let load = useCase()
        _ = try await load.execute(period(.month), now: now, calendar: calendar)
        source.set([Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-12-24", "-6")])
        _ = try await load.execute(period(.year), now: now, calendar: calendar)
        let month = try await load.execute(period(.month), now: now, calendar: calendar)
        #expect(month.reports.first?.spending == Fixtures.eur("11"))
        #expect(month.entries.count == 2)
    }

    /// The month waits for its budgets while the year finds a payment.
    @Test(.timeLimit(.minutes(1))) func aSlowMonthIsNotKeptWithOldRows() async throws {
        let gate = HeldBudgets()
        source.set([Fixtures.entry("2026-12-02", "-5")])
        let load = useCase { _ in
            await gate.wait()
            return ReportBudgets(items: [], isStale: false)
        }
        let (month, now, calendar) = (period(.month), now, calendar)
        let slow = Task { try await load.execute(month, now: now, calendar: calendar) }
        while !gate.isAsked { await Task.yield() }
        source.set([Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-12-24", "-6")])
        _ = try await load.execute(period(.year), now: now, calendar: calendar)
        gate.open()
        _ = try await slow.value
        let again = try await load.execute(month, now: now, calendar: calendar)
        #expect(again.reports.first?.spending == Fixtures.eur("11"))
    }

    /// Two periods ask at once, and the answer to the first question, without the new payment, comes last.
    @Test(.timeLimit(.minutes(1)), arguments: [(PeriodLength.month, PeriodLength.year), (.year, .month)])
    func anOlderAnswerThatComesLastIsNotUsed(first: PeriodLength, second: PeriodLength) async throws {
        let gate = HeldBudgets()
        let asked = Mutex(0)
        let load = LoadReportUseCase(rows: { _ in
            let isFirst = asked.withLock { $0 += 1; return $0 == 1 }
            if isFirst { await gate.wait() }
            let new = isFirst ? [] : [Fixtures.entry("2026-12-24", "-6")]
            return ReportRows(entries: [Fixtures.entry("2026-12-02", "-5")] + new, isComplete: true, isStale: false)
        }, budgets: { _ in nil })
        let (early, late, now, calendar) = (period(first), period(second), now, calendar)
        let slow = Task { try await load.execute(early, now: now, calendar: calendar) }
        while !gate.isAsked { await Task.yield() }
        let quick = try await load.execute(late, now: now, calendar: calendar)
        gate.open()
        let last = try await slow.value
        #expect(quick.reports.first?.spending == Fixtures.eur("11"))
        #expect(last.reports.first?.spending == Fixtures.eur("11"))
    }

    /// The first moment of the next month belongs to that one.
    @Test func theTableEndsWithThePeriod() async throws {
        source.set([Fixtures.entry("2026-11-30", "-5"), Fixtures.entry("2026-12-01", "-7")])
        let november = try await useCase().execute(period(.month, "2026-11-15"), now: now, calendar: calendar)
        #expect(november.entries.map(\.amount) == [Fixtures.eur("-5")])
    }

    @Test func budgetsFromSavedRowsMakeTheWholeReportOld() async throws {
        let load = useCase { _ in ReportBudgets(items: [], isStale: true) }
        #expect(try await load.execute(period(.month), now: now, calendar: calendar).isStale)
    }

    /// Run with TEST_RUNNER_REPORT_PERF=1. The numbers are in docs/performance.md.
    @Test(.enabled(if: ProcessInfo.processInfo.environment["REPORT_PERF"] == "1"), arguments: [10_000, 50_000])
    func howLongAYearTakes(count: Int) throws {
        let categories = ["Dining", "Groceries", "Rent", "Travel", "Income", "Transfer"]
        let entries = (0..<count).map { index in
            ReportEntry(
                id: "\(index)", bookedAt: now.addingTimeInterval(-Double(index) * 63_000_000 / Double(count)),
                merchant: "Shop \(index % 200)", category: categories[index % categories.count],
                amount: Money(minorUnits: Int64(index % 9_000 + 1) * (index % 6 == 4 ? 1 : -1), currency: .eur)
            )
        }
        let clock = ContinuousClock()
        for length in [PeriodLength.month, .year] {
            let scope = ReportScope(period: period(length), now: now, calendar: calendar)
            let times = (0..<20).map { _ in clock.measure { _ = ReportBuilder.reports(for: scope, entries: entries) } }
            print("REPORT_PERF|\(count)|\(length)|median \(times.sorted()[10])|worst \(times.max() ?? .zero)")
        }
    }
}
