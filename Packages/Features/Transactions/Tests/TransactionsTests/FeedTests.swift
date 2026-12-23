import Foundation
import Testing
@testable import Transactions

struct FeedTests {
    private let window = FeedWindow(accountID: "a", nextCursor: "old", oldestBookedAt: row("1", at: 1).bookedAt)

    private func page(_ rows: [Transaction], next: String? = "n") -> TransactionPage {
        TransactionPage(items: rows, nextCursor: next)
    }

    @Test func theFirstPageStartsTheWindow() {
        let change = Feed.refreshing(accountID: "a", window: nil, saved: [], with: page([row("9", at: 9)]))
        #expect(change.delete.isEmpty)
        #expect(change.window.nextCursor == "n")
        #expect(change.window.oldestBookedAt == row("9", at: 9).bookedAt)
    }

    @Test func anOverlappingPageKeepsTheOlderRowsAndCursor() {
        let saved = [row("1", at: 1), row("8", at: 8)]
        let change = Feed.refreshing(
            accountID: "a", window: window, saved: saved, with: page([row("9", at: 9), row("8", at: 8)])
        )
        #expect(change.delete.isEmpty)
        #expect(change.window == window)
    }

    @Test func aRowTheServerDroppedInsideThePageIsDeleted() {
        let saved = [row("1", at: 1), row("7", at: 7), row("8", at: 8)]
        let change = Feed.refreshing(
            accountID: "a", window: window, saved: saved, with: page([row("8", at: 8), row("5", at: 5)])
        )
        #expect(change.delete == ["7"])
    }

    @Test func aPageThatDoesNotReachTheSavedRowsStartsAgain() {
        let change = Feed.refreshing(
            accountID: "a", window: window, saved: [row("1", at: 1)], with: page([row("9", at: 9)])
        )
        #expect(change.delete == ["1"])
        #expect(change.window.nextCursor == "n")
    }

    @Test func aPageThatIsTheWholeHistoryReplacesEverything() {
        let change = Feed.refreshing(
            accountID: "a", window: window, saved: [row("1", at: 1), row("8", at: 8)],
            with: page([row("8", at: 8)], next: nil)
        )
        #expect(change.delete == ["1"])
        #expect(change.window.reachedEnd)
    }

    @Test func nothingOlderThanTheLeastLoadedAccountIsShown() {
        let windows = [
            FeedWindow(accountID: "a", nextCursor: "x", oldestBookedAt: row("", at: 5).bookedAt),
            FeedWindow(accountID: "b", nextCursor: "y", oldestBookedAt: row("", at: 2).bookedAt)
        ]
        let rows = [row("a5", at: 5), row("b2", at: 2, account: "b"), row("b9", at: 9, account: "b")]
        #expect(Feed.visible(rows, windows).map(\.id) == ["b9", "a5"])
        #expect(Feed.windowsToPage(windows).map(\.accountID) == ["a"])
    }

    @Test func completeAccountsHoldNothingBack() {
        let done = FeedWindow(accountID: "a", nextCursor: nil, oldestBookedAt: row("", at: 5).bookedAt)
        #expect(Feed.horizon([done]) == nil)
        #expect(Feed.windowsToPage([done]).isEmpty)
    }

    @Test func aSkippedRowIsRememberedAcrossPagesAndRefreshes() {
        let skipped = row("", at: 7).bookedAt
        let older = TransactionPage(items: [], nextCursor: "x", newestUnreadable: row("", at: 0).bookedAt)
        var marked = window
        marked.newestUnreadable = skipped
        #expect(Feed.appending(older, to: marked).window.newestUnreadable == skipped)
        let refreshed = Feed.refreshing(
            accountID: "a", window: marked, saved: [row("8", at: 8)], with: page([row("8", at: 8)])
        )
        #expect(refreshed.window.newestUnreadable == skipped)
    }

    @Test func groupsByTheDayInThePersonsTimeZone() throws {
        var dubai = Calendar(identifier: .gregorian)
        dubai.timeZone = try #require(TimeZone(identifier: "Asia/Dubai"))
        // 19:59 and 20:01 UTC are two different days in Dubai.
        let rows = [row("b", at: 20 * 60 + 1), row("a", at: 19 * 60 + 59)]
        #expect(DayGroup.grouping(rows, calendar: dubai).map { $0.rows.map(\.id) } == [["b"], ["a"]])
    }
}
