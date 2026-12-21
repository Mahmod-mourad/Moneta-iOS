import Core
import Foundation

struct Transaction: Identifiable, Hashable, Sendable {
    let id: String
    let accountID: String
    let bookedAt: Date
    let summary: String
    let merchant: String
    /// The server's category name. Unknown ones are shown as they are.
    let category: String
    let amount: Money

    /// Newest first. The id settles rows booked in the same instant.
    static func newestFirst(_ lhs: Transaction, _ rhs: Transaction) -> Bool {
        (lhs.bookedAt, lhs.id) > (rhs.bookedAt, rhs.id)
    }

    func matches(_ text: String) -> Bool {
        [summary, merchant, category].contains { $0.localizedCaseInsensitiveContains(text) }
    }
}
