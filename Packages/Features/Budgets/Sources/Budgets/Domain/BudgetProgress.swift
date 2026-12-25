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

    var isOver: Bool { remaining.isNegative }

    /// Rounded down: 79.99% is not 80% yet, and 99.9% must not look like all of it.
    var percent: Int {
        var exact = min(spent.amount * 100 / budget.limit.amount, 9_999)
        var whole = Decimal()
        // Not left to the conversion to Int, which gives 0 for a decimal with many digits.
        NSDecimalRound(&whole, &exact, 0, .down)
        return NSDecimalNumber(decimal: whole).intValue
    }

    var level: Level {
        if spent.amount >= budget.limit.amount { return .reached }
        return percent >= budget.warnAt ? .near : .fine
    }
}

enum BudgetSyncState: Equatable, Sendable {
    case synced
    case pending
    /// The server will not take the change. The person can drop it.
    case refused
}

/// Every budget with what was spent on it in one month.
struct BudgetOverview: Equatable, Sendable {
    let month: BudgetMonth
    let items: [BudgetProgress]
    /// False when a transaction is missing or cannot be read, so more may have been spent.
    let isComplete: Bool
    /// True when the bank could not be reached and the transactions are the saved ones.
    let isStale: Bool
    /// True when the bank has a budget that this version of the app cannot show.
    var missesABudget = false
    /// By category.
    var states: [String: BudgetSyncState] = [:]

    subscript(category: String) -> BudgetProgress? { items.first { $0.budget.category == category } }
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
