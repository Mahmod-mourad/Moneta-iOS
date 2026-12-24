import Foundation

/// The list as it can be shown now.
struct FeedSnapshot: Equatable, Sendable {
    /// Newest first, with no holes.
    let rows: [Transaction]
    let hasMore: Bool
    /// The booking time of the newest row the app had to skip. A total that reaches it is too small.
    var newestUnreadable: Date?
    /// False when the saved list could not be read, so `rows` says nothing about what was spent.
    var isReadable = true

    static let unreadable = FeedSnapshot(rows: [], hasMore: false, isReadable: false)
}

/// How far back the saved list goes after a page was added.
struct FeedReach: Equatable, Sendable {
    let hasMore: Bool
    /// The oldest time that every account covers. Nil when nothing is left to load.
    let oldest: Date?
}

/// What the use cases need from storage and the server. Server calls throw `AppError` or
/// `CancellationError`.
protocol TransactionsRepository: Sendable {
    func cached() async -> FeedSnapshot
    /// Fetches the newest page of each account.
    func refresh(accountIDs: [String]) async throws -> FeedSnapshot
    /// Fetches the next older page where the list is held back.
    func loadMore() async throws -> FeedSnapshot
    /// Fetches one large older page of every incomplete account. Returns how far
    /// the list reaches now. It does not read the list back, so that a long history stays cheap to load.
    func backfill() async throws -> FeedReach
    /// Asks the server, newest first. It answers with the first page of each account.
    func search(_ text: String, accountIDs: [String]) async throws -> SearchResult
}
