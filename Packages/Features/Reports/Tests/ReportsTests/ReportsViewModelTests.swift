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
        }, budgets: { _ in [] }), now: { now }, calendar: { Fixtures.cairo })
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

    @Test func aFailureCanBeTriedAgain() async {
        let box = Failing()
        let now = now
        let model = ReportsViewModel(
            load: LoadReportUseCase(rows: { _ in try box.rows() }, budgets: { _ in [] }),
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
