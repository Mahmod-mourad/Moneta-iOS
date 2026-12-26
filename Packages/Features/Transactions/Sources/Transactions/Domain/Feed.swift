import Foundation

/// How far back one account's saved history reaches.
struct FeedWindow: Equatable, Sendable {
    let accountID: String
    /// The server's opaque mark for the next older page. Nil when there is none.
    let nextCursor: String?
    /// The booking time of the oldest row paged in so far.
    let oldestBookedAt: Date?
    /// The booking time of the newest row that was skipped because it could not be read exactly.
    var newestUnreadable: Date?

    var reachedEnd: Bool { nextCursor == nil }
}

/// One page as the server sent it, newest first.
struct TransactionPage: Equatable, Sendable {
    let items: [Transaction]
    let nextCursor: String?
    var newestUnreadable: Date?
}

/// What to change in the store to take in a page.
struct FeedChange: Equatable, Sendable {
    /// Saved rows of this account to delete before writing the page.
    let delete: Set<String>
    let window: FeedWindow
}

/// The rules for keeping saved pages and new ones in one list without holes.
enum Feed {
    /// The newest page, fetched again.
    /// - Parameter saved: the account's saved rows.
    static func refreshing(
        accountID: String,
        window: FeedWindow?,
        saved: [Transaction],
        with page: TransactionPage
    ) -> FeedChange {
        let fresh = Set(page.items.map(\.id))
        let restart = FeedWindow(
            accountID: accountID,
            nextCursor: page.nextCursor,
            oldestBookedAt: page.items.last?.bookedAt,
            newestUnreadable: page.newestUnreadable
        )
        // The page is the whole history, or it does not touch what was saved: more rows than a
        // page arrived since, and keeping the old ones would hide a hole.
        guard page.nextCursor != nil, let window, saved.contains(where: { fresh.contains($0.id) }),
              let oldest = page.items.last?.bookedAt
        else {
            return FeedChange(delete: Set(saved.map(\.id)).subtracting(fresh), window: restart)
        }
        // Inside the page's range the server is the truth: a row it lacks is gone.
        let vanished = saved.filter { $0.bookedAt > oldest && !fresh.contains($0.id) }
        var kept = window
        kept.newestUnreadable = newest(window.newestUnreadable, page.newestUnreadable)
        return FeedChange(delete: Set(vanished.map(\.id)), window: kept)
    }

    /// The next older page.
    static func appending(_ page: TransactionPage, to window: FeedWindow) -> FeedChange {
        FeedChange(delete: [], window: FeedWindow(
            accountID: window.accountID,
            nextCursor: page.nextCursor,
            oldestBookedAt: page.items.last?.bookedAt ?? window.oldestBookedAt,
            newestUnreadable: newest(window.newestUnreadable, page.newestUnreadable)
        ))
    }

    private static func newest(_ first: Date?, _ second: Date?) -> Date? {
        [first, second].compactMap(\.self).max()
    }

    /// Older than this, some account may have rows that were not fetched yet, so nothing older
    /// is shown. Nil when every account is complete.
    static func horizon(_ windows: [FeedWindow]) -> Date? {
        windows.filter { !$0.reachedEnd }.compactMap(\.oldestBookedAt).max()
    }

    static func visible(_ rows: [Transaction], _ windows: [FeedWindow]) -> [Transaction] {
        let limit = horizon(windows) ?? .distantPast
        return rows.filter { $0.bookedAt >= limit }.sorted(by: Transaction.newestFirst)
    }

    /// The accounts that hold the list back: page these to show older rows.
    static func windowsToPage(_ windows: [FeedWindow]) -> [FeedWindow] {
        let limit = horizon(windows)
        return windows.filter { !$0.reachedEnd && $0.oldestBookedAt == limit }
    }
}
