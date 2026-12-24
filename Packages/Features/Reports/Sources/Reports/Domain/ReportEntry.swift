import Core
import Foundation

/// One transaction as this feature needs it.
struct ReportEntry: Identifiable, Equatable, Sendable {
    let id: String
    let bookedAt: Date
    let merchant: String
    let category: String
    let amount: Money
}

/// What a transaction counts as. The same rules as a spending figure (ADR 020), and a refund has its own total, so that
/// the numbers of a report add up to the rows.
enum EntryKind: Equatable, Sendable {
    case income
    case spending
    /// Money back from a shop. The bank does not say which payment it belongs to.
    case refund
    /// Payments to people and moves between own accounts share one category, so neither counts.
    case transfer

    init(_ entry: ReportEntry) {
        if entry.category == "Transfer" {
            self = .transfer
        } else if entry.amount.isNegative {
            self = .spending
        } else {
            self = entry.category == "Income" ? .income : .refund
        }
    }
}
