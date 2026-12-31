import Core
import Foundation

/// The first and the last day, both included, at midnight in GMT.
struct BankDays: Equatable, Sendable {
    let first: Date
    let last: Date
}

struct BankAccountBalance: Equatable, Sendable {
    let name: String
    let balance: Money
}

struct BankCategorySpending: Equatable, Sendable {
    let category: String
    let payments: Int
    let amount: Money
}

struct BankSpending: Equatable, Sendable {
    let days: BankDays
    /// Nil for all of them.
    let category: String?
    let totals: [Money]
    let byCategory: [BankCategorySpending]
}

/// What was spent in two periods, in one currency.
struct BankPair: Equatable, Sendable {
    let first: Money
    let second: Money

    /// Above zero when more was spent in the second one.
    var difference: Money? { second.subtracting(first) }
}

struct BankComparison: Equatable, Sendable {
    let first: BankDays
    let second: BankDays
    let category: String?
    let spent: [BankPair]
}

struct BankBudget: Equatable, Sendable {
    let category: String
    let limit: Money
    let spent: Money

    /// Below zero when more was spent.
    var left: Money? { limit.subtracting(spent) }
}

struct BankPayment: Equatable, Sendable {
    let day: Date
    let merchant: String
    let category: String
    let amount: Money
}

struct BankPayments: Equatable, Sendable {
    /// The newest of them.
    let shown: [BankPayment]
    /// How many there are.
    let found: Int
    /// Nil when the bank did not read all of them, so a sum would be too small.
    let spent: [Money]?
}

struct BankHelpPage: Equatable, Sendable {
    let title: String
    let text: String
}

/// What the bank looked up for an answer. These amounts never passed through the language model, so they are right even
/// when its words are not.
enum BankFigures: Equatable, Sendable {
    case balances(accounts: [BankAccountBalance], totals: [Money])
    case spending(BankSpending)
    case comparison(BankComparison)
    case budgets([BankBudget])
    case payments(BankPayments)
    case help([BankHelpPage])
}
