import Core
import Foundation

struct Transaction: Identifiable, Hashable, Sendable {
    let id: String
    let accountID: String
    let bookedAt: Date
    let summary: String
    let merchant: String
    /// The server's category name. Unknown ones are shown as they are.
    let bankCategory: String
    let amount: Money
    /// What the person added. Laid over the row when it is read, never saved with it.
    var annotation = Annotation()
    var syncState = AnnotationSyncState.synced

    init(
        id: String, accountID: String, bookedAt: Date, summary: String,
        merchant: String, category: String, amount: Money
    ) {
        self.id = id
        self.accountID = accountID
        self.bookedAt = bookedAt
        self.summary = summary
        self.merchant = merchant
        bankCategory = category
        self.amount = amount
    }

    /// The person's choice, or the bank's.
    var category: String { annotation.category ?? bankCategory }

    /// Newest first. The id settles rows booked in the same instant.
    static func newestFirst(_ lhs: Transaction, _ rhs: Transaction) -> Bool {
        (lhs.bookedAt, lhs.id) > (rhs.bookedAt, rhs.id)
    }

    func matches(_ text: String) -> Bool {
        [summary, merchant, category].contains { $0.localizedCaseInsensitiveContains(text) } || annotationMatches(text)
    }

    /// Only in what the person added, which the server's search does not know.
    func annotationMatches(_ text: String) -> Bool {
        ([annotation.note] + annotation.tags + [annotation.category].compactMap(\.self))
            .contains { $0.localizedCaseInsensitiveContains(text) }
    }
}
