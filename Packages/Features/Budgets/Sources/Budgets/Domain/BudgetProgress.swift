import Core
import Foundation

/// One transaction, as far as budgets care.
struct BudgetEntry: Equatable, Sendable {
    let category: String
    let bookedAt: Date
    let amount: Money
}

struct BudgetProgress: Identifiable, Equatable, Sendable {
    enum Level: Equatable, Sendable {
        case fine
        /// Past the percentage at which the person wants to be told.
        case near
        /// All of it is spent, or more.
        case reached
    }

    let budget: Budget
    let spent: Money
    var id: String { budget.id }

    /// Below zero when more than the limit was spent.
    var remaining: Money { spent.negated.adding(budget.limit) ?? budget.limit }

    /// Rounded down: 79.99% is not 80% yet, and 99.9% must not look like all of it.
    var percent: Int {
        let exact = spent.amount * 100 / budget.limit.amount
        return Int(truncating: NSDecimalNumber(decimal: min(exact, 9_999)))
    }

    var level: Level {
        if spent.amount >= budget.limit.amount { return .reached }
        return percent >= budget.warnAt ? .near : .fine
    }
}

/// Every budget with what was spent on it in one month.
struct BudgetOverview: Equatable, Sendable {
    let month: BudgetMonth
    let items: [BudgetProgress]
    /// False when a transaction is missing or cannot be read, so more may have been spent.
    let isComplete: Bool
    /// True when the bank could not be reached and the transactions are the saved ones.
    let isStale: Bool
}

/// Converts an amount with the demo rates. Nil when there is no rate.
typealias CurrencyConverter = @Sendable (Money, Currency) -> Money?

enum BudgetCalculator {
    /// Payments add up and refunds lower the sum, in the month in which the bank booked them. A month with more
    /// refunds than payments counts as nothing spent. Each amount is converted at full precision, and only the sum is
    /// rounded.
    ///
    /// - Returns: The progress, and whether every amount could be converted.
    static func progress(
        of budgets: [Budget], entries: [BudgetEntry], in month: BudgetMonth, convert: CurrencyConverter
    ) -> (items: [BudgetProgress], isComplete: Bool) {
        let byCategory = Dictionary(grouping: entries.filter { month.contains($0.bookedAt) }, by: \.category)
        var isComplete = true
        let items = budgets.map { budget in
            var total: Decimal = 0
            for entry in byCategory[budget.category] ?? [] {
                guard let amount = convert(entry.amount, budget.limit.currency) else {
                    isComplete = false
                    continue
                }
                total -= amount.amount
            }
            let spent = Money(amount: max(total, 0), currency: budget.limit.currency).rounded()
            return BudgetProgress(budget: budget, spent: spent)
        }
        return (items, isComplete)
    }
}
