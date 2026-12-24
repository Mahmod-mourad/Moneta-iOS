import Core
import Foundation
@testable import Reports
import Testing

/// Writes the reports in docs/samples. Run with TEST_RUNNER_REPORT_SAMPLES=<folder>. Shops and amounts are made up.
@MainActor
@Suite(.enabled(if: ProcessInfo.processInfo.environment["REPORT_SAMPLES"] != nil))
struct SampleReportTests {
    private nonisolated static let names: [String: [String: String]] = [
        "ar": [
            "Rent": "الإيجار", "Groceries": "البقالة", "Dining": "المطاعم", "Transport": "المواصلات",
            "Subscriptions": "الاشتراكات"
        ],
        "de": [
            "Rent": "Miete", "Groceries": "Lebensmittel", "Dining": "Restaurants", "Transport": "Verkehr",
            "Subscriptions": "Abos"
        ]
    ]
    /// Day, amount, category and shop.
    private nonisolated static let payments = """
    01|-950.00|Rent|Landlord
    01|3000.00|Income|Employer
    02|-62.35|Groceries|Green Market
    03|-18.90|Dining|مطعم النيل
    05|-7.20|Transport|City Metro
    06|-9.99|Subscriptions|Music
    08|-81.40|Groceries|Green Market
    10|-42.00|Dining|Blue Bottle
    12|12.35|Groceries|Green Market
    14|-7.20|Transport|City Metro
    17|-55.10|Groceries|Corner Shop
    19|-24.50|Dining|Noodle Bar
    22|-49.00|Transport|Rail Ticket
    """.split(separator: "\n").map { $0.split(separator: "|").map(String.init) }

    @Test(arguments: ["en", "ar", "de"])
    func write(language: String) async throws {
        let entries = Self.payments.map { Fixtures.entry("2026-12-\($0[0])", $0[1], $0[2], shop: $0[3]) }
        let load = LoadReportUseCase(
            rows: { _ in ReportRows(entries: entries, isComplete: true, isStale: false) },
            budgets: { _ in
                ReportBudgets(items: [Self.budget("Groceries", "250"), Self.budget("Dining", "100")], isStale: false)
            }
        )
        let now = Fixtures.date("2026-12-24 12:00")
        let period = ReportPeriod(.month, containing: now, calendar: Fixtures.cairo)
        let set = try await load.execute(period, now: now, calendar: Fixtures.cairo)
        let report = try #require(set.reports.first)
        let text = ReportText(locale: Locale(identifier: language), timeZone: Fixtures.cairo.timeZone) { name, _ in
            Self.names[language]?[name] ?? name
        }
        let folder = URL(filePath: ProcessInfo.processInfo.environment["REPORT_SAMPLES"] ?? "")
        try ReportPDF.data(set, report, text: text).write(to: folder.appending(path: "report-\(language).pdf"))
    }

    /// Worked out from the payments above, so that the sample agrees with itself.
    private nonisolated static func budget(_ category: String, _ limit: String) -> ReportBudget {
        let amounts = payments.filter { $0[2] == category }.compactMap { Decimal(string: $0[1]) }
        let spent = -amounts.reduce(0, +)
        let limit = Fixtures.eur(limit)
        let percent = NSDecimalNumber(decimal: spent / limit.amount * 100).intValue
        return ReportBudget(
            category: category, limit: limit, spent: Money(amount: spent, currency: .eur), percent: percent
        )
    }
}
