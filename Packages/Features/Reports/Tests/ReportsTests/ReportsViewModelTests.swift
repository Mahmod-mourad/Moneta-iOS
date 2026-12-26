import Core
import Foundation
@testable import Reports
import Synchronization
import Testing

@MainActor
struct ReportsViewModelTests {
    private let now = Fixtures.date("2026-12-24 12:00")

    private func model(_ entries: [ReportEntry]) -> ReportsViewModel {
        let now = now
        return ReportsViewModel(load: LoadReportUseCase(rows: { _ in
            ReportRows(entries: entries, isComplete: true, isStale: false)
        }, budgets: { _ in nil }), now: { now }, calendar: { Fixtures.cairo })
    }

    @Test func itStartsWithThisMonthAndDoesNotGoToTheFuture() async {
        let model = model([Fixtures.entry("2026-12-02", "-5")])
        await model.show()
        #expect(model.period.start == Fixtures.date("2026-12-01"))
        #expect(!model.canGoForward)
        model.step(by: 1)
        #expect(model.period.start == Fixtures.date("2026-12-01"))
        model.step(by: -1)
        #expect(model.period.start == Fixtures.date("2026-11-01"))
        #expect(model.canGoForward)
    }

    @Test func aShorterPeriodStartsAtTheEndOfTheLongerOne() {
        let model = model([])
        model.length = .year
        model.step(by: -1)
        model.length = .month
        #expect(model.period.start == Fixtures.date("2025-12-01"))
        model.length = .year
        model.step(by: 1)
        model.length = .month
        #expect(model.period.start == Fixtures.date("2026-12-01"), "The rest of this year is in the future")
    }

    @Test func anotherPeriodIsSaidAloudWithItsSpending() async {
        let text = ReportText(locale: Locale(identifier: "en"), timeZone: Fixtures.cairo.timeZone) { name, _ in name }
        let model = model([Fixtures.entry("2026-12-02", "-5")])
        #expect(model.spokenResult(text) == nil, "It is still loading")
        await model.show()
        #expect(model.spokenResult(text) == "December 2026. Spending: €5.00")
        for _ in 0..<12 { model.step(by: -1) }
        await model.show()
        #expect(model.spokenResult(text) == "December 2025. Nothing in this period")
    }

    @Test func aStepInAChartStopsAtBothEnds() {
        let items = [1, 2, 3]
        #expect(items.step(1, from: 1) == 2)
        #expect(items.step(5, from: 2) == 3)
        #expect(items.step(-1, from: 1) == 1)
        #expect(items.step(1, from: nil) == 1)
        #expect([Int]().step(1, from: nil) == nil)
    }

    /// November has more payments in pounds, which would come first there.
    @Test func theCurrencyDoesNotChangeByItselfBetweenMonths() async {
        let model = model([
            Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-11-02", "-5"),
            Fixtures.entry("2026-11-03", "-9", currency: .egp), Fixtures.entry("2026-11-04", "-9", currency: .egp)
        ])
        await model.show()
        model.step(by: -1)
        await model.show()
        #expect(model.currencies.first == .egp)
        #expect(model.report?.currency == .eur)
    }

    @Test func theChosenCurrencyStaysWhenItCan() async {
        let model = model([
            Fixtures.entry("2026-12-02", "-5"), Fixtures.entry("2026-12-02", "-9", currency: .egp),
            Fixtures.entry("2026-06-02", "-5")
        ])
        await model.show()
        #expect(model.currencies.count == 2)
        model.currency = .egp
        #expect(model.report?.currency == .egp)
        while model.period.start > Fixtures.date("2026-06-01") { model.step(by: -1) }
        await model.show()
        #expect(model.report?.currency == .eur, "There were no pounds in June")
        while model.canGoForward { model.step(by: 1) }
        await model.show()
        #expect(model.report?.currency == .egp)
    }

    @Test func theNumbersOfAnotherPeriodAreNeverUnderItsName() async {
        let now = now
        let gate = Gate(held: 2)
        let model = ReportsViewModel(
            load: LoadReportUseCase(rows: { _ in await gate.rows() }, budgets: { _ in nil }),
            now: { now }, calendar: { Fixtures.cairo }
        )
        await model.show()
        #expect(model.set?.period == model.period)
        model.step(by: -1)
        let shown = Task { await model.show() }
        while await gate.asked < 2 { await Task.yield() }
        #expect(model.state == .loading)
        await gate.open()
        await shown.value
        #expect(model.set?.period == model.period)
    }

    /// The first request is slow, and the bank has something new for the second.
    @Test func anOlderRequestDoesNotReplaceANewerOne() async {
        let gate = Gate()
        let now = now
        let model = ReportsViewModel(
            load: LoadReportUseCase(rows: { _ in await gate.rows() }, budgets: { _ in nil }),
            now: { now }, calendar: { Fixtures.cairo }
        )
        let old = Task { await model.show() }
        while await gate.asked == 0 { await Task.yield() }
        await model.refresh()
        await gate.open()
        await old.value
        #expect(model.report?.spending == Fixtures.eur("2"))
    }

    @Test func aMonthStaysTheSameMonthInAnotherTimeZone() async {
        var calendar = Fixtures.cairo
        let now = now
        let model = ReportsViewModel(
            load: LoadReportUseCase(rows: { _ in
                ReportRows(entries: [], isComplete: true, isStale: false)
            }, budgets: { _ in nil }), now: { now }, calendar: { calendar }
        )
        calendar = Fixtures.calendar("America/New_York")
        await model.refresh()
        #expect(model.period.start == Fixtures.date("2026-12-01", calendar))
    }

    @Test func aFailureCanBeTriedAgain() async {
        let box = Failing()
        let now = now
        let model = ReportsViewModel(
            load: LoadReportUseCase(rows: { _ in try box.rows() }, budgets: { _ in nil }),
            now: { now }, calendar: { Fixtures.cairo }
        )
        await model.show()
        #expect(model.state == .failed)
        box.fix()
        await model.retry()
        #expect(model.set?.isComplete == true)
    }
}

private final class Failing: Sendable {
    private let fails = Mutex(true)
    func fix() { fails.withLock { $0 = false } }
    func rows() throws -> ReportRows {
        if fails.withLock({ $0 }) { throw AppError.offline }
        return ReportRows(entries: [], isComplete: true, isStale: false)
    }
}

/// Holds one answer until it is opened. The first has one payment of 1, the second one of 2.
private actor Gate {
    private(set) var asked = 0
    private var isOpen = false
    private let held: Int

    init(held: Int = 1) { self.held = held }

    func open() { isOpen = true }

    func rows() async -> ReportRows {
        asked += 1
        let mine = asked
        while mine == held, !isOpen { await Task.yield() }
        return ReportRows(entries: [Fixtures.entry("2026-12-02", "-\(mine)")], isComplete: true, isStale: false)
    }
}
