import Foundation

enum TransactionSort: CaseIterable, Sendable {
    case newest
    case oldest
    case largest
    case smallest

    var isByAmount: Bool { self == .largest || self == .smallest }
}

/// What to show and in which order. Amounts are compared without their sign, and only inside one
/// account: amounts in different currencies are never compared.
struct TransactionFilter: Hashable, Sendable {
    var accountID: String?
    /// First and last day to include.
    var from: Date?
    var through: Date?
    var categories: Set<String> = []
    var minimum: Decimal?
    var maximum: Decimal?
    var sort = TransactionSort.newest

    /// True when some rows may be left out.
    var isNarrowing: Bool {
        accountID != nil || from != nil || through != nil || !categories.isEmpty
    }

    var isActive: Bool { isNarrowing || sort != .newest }

    /// Drops the amount rules when no single account is chosen, and turns around a range that was chosen backwards.
    var normalized: TransactionFilter {
        var copy = self
        if let from, let through, from > through { (copy.from, copy.through) = (through, from) }
        if accountID == nil {
            (copy.minimum, copy.maximum) = (nil, nil)
            if sort.isByAmount { copy.sort = .newest }
        } else if let minimum, let maximum, minimum > maximum {
            (copy.minimum, copy.maximum) = (maximum, minimum)
        }
        return copy
    }

    /// Whether rows older than `horizon` could belong in the answer.
    func needsHistory(before horizon: Date, calendar: Calendar) -> Bool {
        guard isActive else { return false }
        // A date range that starts inside what is loaded is complete already.
        guard sort == .newest, let from = normalized.from else { return true }
        return calendar.startOfDay(for: from) < horizon
    }

    /// `rows` must be newest first.
    func apply(to rows: [Transaction], calendar: Calendar) -> [Transaction] {
        let rules = normalized
        let start = rules.from.map { calendar.startOfDay(for: $0) }
        let end = rules.through.flatMap { calendar.date(byAdding: .day, value: 1, to: calendar.startOfDay(for: $0)) }
        let kept = rows.filter { row in
            (rules.accountID == nil || row.accountID == rules.accountID)
                && (rules.categories.isEmpty || rules.categories.contains(row.category))
                && row.bookedAt >= (start ?? .distantPast)
                && row.bookedAt < (end ?? .distantFuture)
                && rules.includes(abs(row.amount.amount))
        }
        return rules.ordered(kept)
    }

    private func includes(_ size: Decimal) -> Bool {
        size >= (minimum ?? 0) && maximum.map { size <= $0 } != false
    }

    private func ordered(_ rows: [Transaction]) -> [Transaction] {
        switch sort {
        case .newest: rows
        case .oldest: rows.reversed()
        case .largest: rows.sorted { abs($0.amount.amount) > abs($1.amount.amount) }
        case .smallest: rows.sorted { abs($0.amount.amount) < abs($1.amount.amount) }
        }
    }
}
