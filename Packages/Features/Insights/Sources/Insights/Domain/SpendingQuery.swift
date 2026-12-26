import Foundation

enum SpendingPeriod: Equatable, Sendable {
    case thisMonth
    case lastMonth
    /// 1 to 12: the latest such month that has started.
    case month(Int)
    case thisYear
    case lastDays(Int)
}

enum SpendingAggregate: Equatable, Sendable {
    case total, count, average, largest
}

/// What an interpreter understood. It is untrusted until `QueryValidator` accepts it.
struct QueryProposal: Equatable, Sendable {
    var categories: [String] = []
    var period: SpendingPeriod = .thisMonth
    var aggregate: SpendingAggregate = .total
    var merchant: String?
    var accountName: String?
    /// The question has a word for money going out, so an income figure cannot be its answer.
    var asksForSpending = false
}

/// A question the code can run. Empty `categories` means all spending.
struct SpendingQuery: Equatable, Sendable {
    let categories: Set<String>
    /// The start is part of the range and the end is not.
    let range: Range<Date>
    let aggregate: SpendingAggregate
    let merchant: String?
    let account: LedgerAccount?
}

/// The names a question may use.
struct QuestionContext: Equatable, Sendable {
    let merchants: [String]
    let accounts: [LedgerAccount]
}
