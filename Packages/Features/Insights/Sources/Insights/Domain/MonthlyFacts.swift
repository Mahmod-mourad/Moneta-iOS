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
        let now = figures(month, entries, categories: [])
        let earlier = figures(before, entries, categories: [])
        return now.map { figure in
            let currency = figure.amount.currency
            let top = Set(figure.rows.map(\.category)).compactMap { name in
                Self.figures(month, entries, categories: [name])
                    .first { $0.amount.currency == currency }
                    .map { Category(name: name, amount: $0.amount) }
            }
            .sorted { ($0.amount.amount, $1.name) > ($1.amount.amount, $0.name) }
            return MonthlyFacts(
                total: figure.amount,
                previous: earlier.first { $0.amount.currency == currency }?.amount,
                top: Array(top.prefix(3))
            )
        }
    }

    private static func figures(
        _ range: Range<Date>, _ entries: [LedgerEntry], categories: Set<String>
    ) -> [SpendingFigure] {
        let query = SpendingQuery(
            categories: categories, range: range, aggregate: .total, merchant: nil, account: nil
        )
        return QueryEngine.run(query, on: entries)
    }
}
