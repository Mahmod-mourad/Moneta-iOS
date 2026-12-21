import Core
import Foundation

enum AccountKind: String, Sendable, CaseIterable {
    case current
    case travel
    case savings
    case other
}

struct Account: Identifiable, Equatable, Sendable {
    let id: String
    let name: String
    let kind: AccountKind
    let balance: Money
}

/// The accounts as last read from the server, and when.
struct AccountsSnapshot: Equatable, Sendable {
    let accounts: [Account]
    let updatedAt: Date
    /// False when the server sent an account this app cannot read.
    var isComplete = true
}
