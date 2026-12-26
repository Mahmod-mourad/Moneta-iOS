import Core
import Foundation

/// How much the person wants to spend on one category in a calendar month.
struct Budget: Identifiable, Equatable, Sendable {
    let category: String
    let limit: Money
    /// From how many percent the person wants to be told.
    let warnAt: Int

    /// One budget per category, so two phones cannot make two of them.
    var id: String { category }
}

enum BudgetRules {
    /// The server's names of what money is spent on. "Income" and "Transfer" are not spending.
    static let categories = [
        "Dining", "Entertainment", "Groceries", "Health", "Rent", "Shopping", "Subscriptions", "Transport", "Travel",
        "Utilities"
    ]
    static let warnings = Array(stride(from: 50, through: 95, by: 5))
    /// What the server takes. Another app may offer other steps than this one.
    static let allowedWarnings = 50...95
    static let usualWarning = 80
    static let largestLimit = Decimal(9_999_999)

    /// Why a limit cannot be used. Never carries what was typed.
    enum LimitIssue: Error, Equatable {
        case missing
        case invalid
        case tooLarge
    }

    static func limit(from text: String, in currency: Currency) throws(LimitIssue) -> Money {
        let plain = AmountText.normalized(text)
        guard !plain.isEmpty else { throw .missing }
        guard let money = Money(decimalString: plain, currency: currency), money.amount > 0 else { throw .invalid }
        guard money.amount <= largestLimit else { throw .tooLarge }
        return money
    }
}
