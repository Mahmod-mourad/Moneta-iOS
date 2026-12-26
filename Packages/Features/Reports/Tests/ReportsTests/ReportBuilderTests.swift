import Core
import Foundation
@testable import Reports
import Testing

@Suite("The numbers of a report")
struct ReportBuilderTests {
    private let eur = Fixtures.eur

    @Test func incomeSpendingAndRefundsAreKeptApartAndTransfersAreLeftOut() throws {
        let report = try #require(Fixtures.reports([
            Fixtures.entry("2026-11-01", "3000", "Income", shop: "Employer"),
            Fixtures.entry("2026-11-02", "-40.10"),
            Fixtures.entry("2026-11-03", "-59.90", "Shopping", shop: "Store"),
            Fixtures.entry("2026-11-04", "20", "Shopping", shop: "Store"),
            Fixtures.entry("2026-11-05", "-500", "Transfer", shop: "Savings"),
            Fixtures.entry("2026-11-05", "500", "Transfer", shop: "Main")
        ]).first)
        #expect(report.income == eur("3000"))
        #expect(report.spending == eur("100"))
        #expect(report.refunds == eur("20"))
        #expect(report.net == eur("2920"))
    }

    @Test func aPeriodWithoutTransactionsHasNoReport() {
        #expect(Fixtures.reports([]).isEmpty)
        #expect(Fixtures.reports([Fixtures.entry("2025-01-01", "-5")]).isEmpty)
    }

    @Test func aMonthBetweenBusyOnesIsEmptyAndKeepsTheChartOverTime() throws {
        let report = try #require(Fixtures.reports([Fixtures.entry("2026-10-02", "-5")]).first)
        #expect(report.isEmpty)
        #expect(report.categories.isEmpty)
        #expect(report.months.map(\.spending.amount) == [0, 0, 0, 0, 5, 0])
        #expect(report.change == -1)
    }

    @Test func currenciesAreNeverAddedAndTheMostUsedOneComesFirst() {
        let reports = Fixtures.reports([
            Fixtures.entry("2026-11-02", "-10"), Fixtures.entry("2026-11-03", "-10"),
            Fixtures.entry("2026-11-02", "-900", currency: .egp)
        ])
        #expect(reports.map(\.currency) == [.eur, .egp])
        #expect(reports.map(\.spending.amount) == [20, 900])
    }

    @Test func categoriesAreSortedAndTheirSharesAddUpToAll() throws {
        let report = try #require(Fixtures.reports([
            Fixtures.entry("2026-11-02", "-10", "Health"), Fixtures.entry("2026-11-03", "-20"),
            Fixtures.entry("2026-11-04", "-5"), Fixtures.entry("2026-11-04", "-15", "Travel")
        ]).first)
        #expect(report.categories.map(\.name) == ["Dining", "Travel", "Health"])
        #expect(report.categories.map(\.count) == [2, 1, 1])
        #expect(report.categories.map(\.share) == [0.5, 0.3, 0.2])
    }

    @Test func fiveShopsAndFivePaymentsAreEnough() throws {
        let rows = (1...7).map { Fixtures.entry("2026-11-0\($0)", "-\($0)", shop: "Shop \($0)") }
        let report = try #require(Fixtures.reports(rows).first)
        #expect(report.merchants.map(\.name) == ["Shop 7", "Shop 6", "Shop 5", "Shop 4", "Shop 3"])
        #expect(report.largest.map(\.amount.amount) == [-7, -6, -5, -4, -3])
    }

    @Test func theLineGrowsDayByDayAndStopsToday() throws {
        let rows = [
            Fixtures.entry("2026-12-01", "-5"), Fixtures.entry("2026-12-03 23:59:59", "-7"),
            Fixtures.entry("2026-12-04", "-1")
        ]
        let report = try #require(Fixtures.reports(rows, on: "2026-12-05", now: "2026-12-05 08:00").first)
        #expect(report.days.map(\.total.amount) == [5, 5, 12, 13, 13])
        #expect(report.days.last?.total == report.spending)
    }

    @Test func rowsOnTheEdgeOfAMonthBelongToOneMonthOnly() throws {
        let rows = [
            Fixtures.entry("2026-10-31 23:59:59", "-1"), Fixtures.entry("2026-11-01", "-2"),
            Fixtures.entry("2026-11-30 23:59:59", "-4"), Fixtures.entry("2026-12-01", "-8")
        ]
        let report = try #require(Fixtures.reports(rows).first)
        #expect(report.spending.amount == 6)
        #expect(report.previousSpending?.amount == 1)
        #expect(report.months.last?.spending.amount == 6)
    }

    /// 23:30 on 30 November in Berlin is already December in Dubai.
    @Test func theMonthIsTheOneWhereThePersonIs() {
        let berlin = Fixtures.calendar("Europe/Berlin")
        let row = Fixtures.entry("2026-11-30 23:30", "-9", calendar: berlin)
        #expect(Fixtures.reports([row], calendar: berlin).first?.spending.amount == 9)
        let dubai = Fixtures.calendar("Asia/Dubai")
        #expect(Fixtures.reports([row], calendar: dubai).first?.isEmpty != false)
        #expect(Fixtures.reports([row], on: "2026-12-01", calendar: dubai).first?.spending.amount == 9)
    }

    @Test func manySmallAmountsAddUpExactly() throws {
        let rows = (0..<1000).map { index in
            ReportEntry(
                id: "\(index)", bookedAt: Fixtures.date("2026-11-10"), merchant: "Kiosk", category: "Dining",
                amount: eur("-0.10")
            )
        }
        #expect(try #require(Fixtures.reports(rows).first).spending == eur("100"))
    }
}

@MainActor
struct WidgetSpendingTests {
    private let month = DateInterval(start: Fixtures.date("2026-12-01"), end: Fixtures.date("2027-01-01"))

    private struct Row {
        let day, amount, category: String
        let currency: Currency
        init(_ day: String, _ amount: String, _ category: String, _ currency: Currency) {
            (self.day, self.amount, self.category, self.currency) = (day, amount, category, currency)
        }
    }

    private func spending(
        _ rows: [Row], isComplete: Bool = true, rate: Decimal? = 2
    ) -> (amount: Money, isConverted: Bool)? {
        let transactions = rows.enumerated().map { index, row in
            ReportTransaction(
                id: "\(index)", bookedAt: Fixtures.date(row.day), merchant: "Shop", category: row.category,
                amount: Money(amount: Decimal(string: row.amount) ?? .nan, currency: row.currency)
            )
        }
        let history = ReportHistory(transactions: transactions, isComplete: isComplete, isStale: false)
        return ReportsModule.spending(in: month, of: history) { money in
            if money.currency == .eur { return money }
            return rate.map { Money(amount: money.amount * $0, currency: .eur) }
        }
    }

    @Test func itCountsAsAReportDoesAndConverts() {
        let rows = [
            Row("2026-12-02", "-10", "Dining", .eur), Row("2026-12-02", "-3", "Dining", .usd),
            Row("2026-12-02", "4", "Dining", .eur), Row("2026-12-02", "-50", "Transfer", .eur),
            Row("2026-12-02", "900", "Income", .eur), Row("2026-11-30", "-7", "Dining", .eur)
        ]
        #expect(spending(rows)?.amount == Fixtures.eur("16"))
        #expect(spending(rows)?.isConverted == true)
        #expect(spending(Array(rows.suffix(4)))?.isConverted == false)
        #expect(spending([])?.amount == Fixtures.eur("0"))
    }

    @Test func aTotalThatWouldBeTooSmallIsNotGiven() {
        #expect(spending([Row("2026-12-02", "-10", "Dining", .eur)], isComplete: false) == nil)
        #expect(spending([Row("2026-12-02", "-10", "Dining", .usd)], rate: nil) == nil)
    }

    /// A year has all its months in the chart, also those that have not begun.
    @Test func theChartStartsOnAMonthThatHasBegun() throws {
        let entries = [Fixtures.entry("2026-03-05", "-10")]
        let running = try #require(Fixtures.reports(entries, .year, on: "2026-03-10", now: "2026-03-10 12:00").first)
        #expect(running.months.count == 12)
        #expect(running.latestMonth?.month == Fixtures.date("2026-03-01"))
        let past = try #require(Fixtures.reports(entries, .year, on: "2026-03-10", now: "2027-02-10").first)
        #expect(past.latestMonth?.month == Fixtures.date("2026-12-01"))
    }
}
