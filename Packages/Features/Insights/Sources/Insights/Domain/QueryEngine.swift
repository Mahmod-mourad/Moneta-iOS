import Core
import Foundation

/// The result for one currency. Different currencies are never added together.
struct SpendingFigure: Equatable, Sendable {
    /// The total, the average or the largest amount, as a positive number.
    let amount: Money
    /// Newest first: the rows the figure comes from. For the largest amount, only the rows of that size.
    let rows: [LedgerEntry]
}

/// Every number on screen is computed here.
enum QueryEngine {
    static func run(_ query: SpendingQuery, on entries: [LedgerEntry]) -> [SpendingFigure] {
        let shop = query.merchant.map(TextNormalizer.words)
        let matching = entries.filter { entry in
            // Compared as words, because a bank writes one shop in several ways.
            matches(entry, query) && (shop == nil || TextNormalizer.words(entry.merchant) == shop)
        }
        return Dictionary(grouping: matching, by: \.amount.currency)
            .sorted { $0.key.rawValue < $1.key.rawValue }
            .map { currency, rows in figure(query.aggregate, rows: rows, currency: currency) }
    }

    private static func matches(_ entry: LedgerEntry, _ query: SpendingQuery) -> Bool {
        guard query.range.contains(entry.bookedAt) else { return false }
        if let account = query.account, entry.accountID != account.id { return false }
        if !query.categories.isEmpty, !query.categories.contains(entry.category) { return false }
        // Income is money in. Everything else is money out: transfers count only when asked for, and a
        // refund does not lower the figure (ADR 020).
        if query.categories == [Categories.income] { return entry.amount.amount > 0 }
        if entry.category == Categories.transfer, query.categories.isEmpty { return false }
        return entry.amount.amount < 0
    }

    private static func figure(
        _ aggregate: SpendingAggregate, rows: [LedgerEntry], currency: Currency
    ) -> SpendingFigure {
        let sizes = rows.map { abs($0.amount.amount) }
        let total = sizes.reduce(Decimal.zero, +)
        let value: Decimal = switch aggregate {
        case .total, .count: total
        case .average: total / Decimal(rows.count)
        case .largest: sizes.max() ?? 0
        }
        let shown = aggregate == .largest ? rows.filter { abs($0.amount.amount) == value } : rows
        let sorted = shown.sorted { ($0.bookedAt, $0.id) > ($1.bookedAt, $1.id) }
        return SpendingFigure(amount: Money(amount: value, currency: currency).rounded(), rows: sorted)
    }
}
