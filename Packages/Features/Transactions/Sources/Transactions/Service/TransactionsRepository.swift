import Foundation

/// The list as it can be shown now.
struct FeedSnapshot: Equatable, Sendable {
    /// Newest first, with no holes.
    let rows: [Transaction]
    let hasMore: Bool
    /// The booking time of the newest row the app had to skip. A total that reaches it is too small.
    var newestUnreadable: Date?
}

/// What the use cases need from storage and the server. Server calls throw `AppError` or
/// `CancellationError`.
protocol TransactionsRepository: Sendable {
    func cached() async -> FeedSnapshot
    /// Fetches the newest page of each account.
    func refresh(accountIDs: [String]) async throws -> FeedSnapshot
    /// Fetches the next older page where the list is held back.
    func loadMore() async throws -> FeedSnapshot
    /// Fetches one large older page of every incomplete account. Returns whether more is left.
    /// It does not read the list back, so that a long history stays cheap to load.
    func backfill() async throws -> Bool
    /// Asks the server, newest first. It answers with the first page of each account.
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult
}
