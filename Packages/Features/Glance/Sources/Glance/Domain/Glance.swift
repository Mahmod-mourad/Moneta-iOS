import Core
import Foundation

/// What is shown outside the app: in widgets and in answers from Siri. Nothing else leaves the app this way (ADR 031).
struct Glance: Codable, Equatable, Sendable {
    /// Another format is not read, so an old widget never misreads a new file.
    static let currentVersion = 1

    enum Content: Codable, Equatable, Sendable {
        /// The person hides balances or uses the app lock. The numbers are not in the file at all.
        case hidden
        case shown(GlanceNumbers)
    }

    var version = currentVersion
    let savedAt: Date
    /// The language chosen in the app, which can differ from the phone's.
    let language: String
    let content: Content
}

/// Totals only: no account, no name, no single transaction.
public struct GlanceNumbers: Codable, Equatable, Sendable {
    /// All accounts together. Nil when one of them is missing.
    let total: Money?
    /// Nil when a transaction is missing.
    let monthSpending: Money?
    /// Nil when what was spent on them is not known.
    let budgets: [GlanceBudget]?
    /// The month that the spending and the budgets are about.
    let month: DateInterval
    /// Which sums have money of another currency in them. The rates are not live ones, so it is said next to them.
    let converted: Set<Sum>

    public enum Sum: String, Codable, Sendable { case total, monthSpending }

    public init(
        total: Money?, monthSpending: Money?, budgets: [GlanceBudget]?, month: DateInterval, converted: Set<Sum> = []
    ) {
        self.total = total
        self.monthSpending = monthSpending
        // The fullest first, because a widget has room for few.
        self.budgets = budgets?.sorted { ($0.percent, $1.category) > ($1.percent, $0.category) }
        self.month = month
        self.converted = converted
    }

    /// The numbers that are still true in another month.
    var withoutMonth: Self { Self(total: total, monthSpending: nil, budgets: nil, month: month, converted: converted) }
}

public struct GlanceBudget: Codable, Equatable, Identifiable, Sendable {
    public enum Level: String, Codable, Sendable { case fine, near, reached }

    /// The server's word, for the link.
    let category: String
    let name: String
    let limit: Money
    let spent: Money
    let percent: Int
    let level: Level
    public var id: String { category }

    public init(category: String, name: String, limit: Money, spent: Money, percent: Int, level: Level) {
        self.category = category
        self.name = name
        self.limit = limit
        self.spent = spent
        self.percent = percent
        self.level = level
    }

    /// Never below zero: "0% left" is said for a budget that is overspent too.
    var percentLeft: Int { max(100 - percent, 0) }

    /// One warning: this budget at this level in this month. The month is there so that the next one warns again.
    func warningID(in month: DateInterval) -> String {
        "\(category)|\(level.rawValue)|\(Int(month.start.timeIntervalSince1970))"
    }
}
