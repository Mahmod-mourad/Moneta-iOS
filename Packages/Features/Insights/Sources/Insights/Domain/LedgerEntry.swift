import Core
import Foundation

/// One transaction as this feature needs it.
struct LedgerEntry: Identifiable, Equatable, Sendable {
    let id: String
    let accountID: String
    let bookedAt: Date
    let merchant: String
    let category: String
    let amount: Money
}

struct LedgerAccount: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
}
