import Core
import Foundation

/// Everything a report shows, in one currency. Different currencies are never added together, so a total can be checked
/// against the list of transactions.
struct Report: Equatable, Sendable {
    struct Slice: Identifiable, Equatable, Sendable {
        /// The category or the shop, as the bank calls it.
        let name: String
        let amount: Money
        let count: Int
        /// Part of all spending, from 0 to 1.
        let share: Decimal
        var id: String { name }
    }

    struct MonthFlow: Identifiable, Equatable, Sendable {
        let month: Date
        let income: Money
        let spending: Money
        var id: Date { month }
    }

    struct DayTotal: Identifiable, Equatable, Sendable {
        let day: Date
        /// Spent from the start of the period to the end of this day.
        let total: Money
        var id: Date { day }
    }

    let currency: Currency
    let period: ReportPeriod
    let income: Money
    let spending: Money
    let refunds: Money
    /// Nil when nothing was spent in this currency in the period before.
    let previousSpending: Money?
    let isPreviousCut: Bool
    /// Largest first.
    let categories: [Slice]
    /// Largest first, five at most.
    let merchants: [Slice]
    let days: [DayTotal]
    let months: [MonthFlow]
    /// The largest payments, five at most.
    let largest: [ReportEntry]

    /// Where the chart over time starts: the last month that has begun.
    var latestMonth: MonthFlow? {
        guard let today = days.last?.day else { return months.last }
        return months.last { $0.month <= today } ?? months.last
    }

    var isEmpty: Bool { income.isZero && spending.isZero && refunds.isZero }

    /// What came in and what came back, less what was spent.
    var net: Money { Money(amount: income.amount + refunds.amount - spending.amount, currency: currency) }

    /// Such as 0.12 for 12% more than before. Nil when there is nothing to compare with.
    var change: Decimal? {
        guard let previousSpending, !previousSpending.isZero else { return nil }
        return (spending.amount - previousSpending.amount) / previousSpending.amount
    }
}
