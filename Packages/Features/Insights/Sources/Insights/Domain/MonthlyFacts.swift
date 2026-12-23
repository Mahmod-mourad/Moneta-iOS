import Core
import Foundation

/// What happened last month in one currency. Computed here, never by a model.
struct MonthlyFacts: Equatable, Sendable {
    struct Category: Equatable, Sendable {
        let name: String
        let amount: Money
    }

    let total: Money
    /// Nil when the month before had no spending in this currency.
    let previous: Money?
    /// Largest first, three at most.
    let top: [Category]

    enum Change: Equatable, Sendable {
        case more, less, same, unknown
    }

    var change: Change {
        guard let previous else { return .unknown }
        if total.amount == previous.amount { return .same }
        return total.amount > previous.amount ? .more : .less
    }

    static func compute(month: Range<Date>, before: Range<Date>, entries: [LedgerEntry]) -> [MonthlyFacts] {
        let now = figures(month, entries)
        let earlier = figures(before, entries)
        return now.map { figure in
            let currency = figure.amount.currency
            // From the rows of the total, so that the parts can never exceed it.
            let top = Dictionary(grouping: figure.rows, by: \.category).map { name, rows in
                let sum = rows.reduce(Decimal.zero) { $0 + abs($1.amount.amount) }
                return Category(name: name, amount: Money(amount: sum, currency: currency).rounded())
            }
            .sorted { ($0.amount.amount, $1.name) > ($1.amount.amount, $0.name) }
            return MonthlyFacts(
                total: figure.amount,
                previous: earlier.first { $0.amount.currency == currency }?.amount,
                top: Array(top.prefix(3))
            )
        }
    }

    private static func figures(_ range: Range<Date>, _ entries: [LedgerEntry]) -> [SpendingFigure] {
        let query = SpendingQuery(
            categories: [], range: range, aggregate: .total, merchant: nil, account: nil
        )
        return QueryEngine.run(query, on: entries)
    }
}
