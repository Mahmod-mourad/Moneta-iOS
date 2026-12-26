import Core

/// A budget and how much of it was used in one month, as the Budgets feature works it out.
public struct ReportBudget: Identifiable, Equatable, Sendable {
    public let category: String
    public let limit: Money
    public let spent: Money
    /// Rounded down. 100 or more when the limit is reached.
    public let percent: Int
    public var id: String { category }

    public init(category: String, limit: Money, spent: Money, percent: Int) {
        self.category = category
        self.limit = limit
        self.spent = spent
        self.percent = percent
    }

    var isReached: Bool { spent.amount >= limit.amount }
}
