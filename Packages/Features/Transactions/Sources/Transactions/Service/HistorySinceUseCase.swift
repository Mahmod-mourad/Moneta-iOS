import Foundation

/// The rows back to a date, and how far they can be trusted.
struct HistorySince: Equatable, Sendable {
    let rows: [Transaction]
    /// False when rows in the range could not be loaded or read, so a total would be too small.
    let isComplete: Bool
    /// True when the server could not be asked and only saved rows are here.
    let isStale: Bool
}

/// Loads pages until the list reaches back past a date.
struct HistorySinceUseCase: Sendable {
    let repository: any TransactionsRepository
    let accounts: AccountsProvider
    var mostPages = 200

    func execute(_ date: Date) async throws -> HistorySince {
        var isStale = false
        var snapshot: FeedSnapshot
        do {
            snapshot = try await repository.refresh(accountIDs: try await accounts().map(\.id))
        } catch {
            try Task.checkCancellation()
            snapshot = await repository.cached()
            if snapshot.rows.isEmpty { throw error }
            isStale = true
        }
        var pages = 0
        while !reaches(date, snapshot), !isStale, pages < mostPages {
            try Task.checkCancellation()
            do {
                _ = try await repository.backfill()
            } catch {
                try Task.checkCancellation()
                break
            }
            snapshot = await repository.cached()
            pages += 1
        }
        return HistorySince(rows: snapshot.rows, isComplete: isComplete(date, snapshot), isStale: isStale)
    }

    private func isComplete(_ date: Date, _ snapshot: FeedSnapshot) -> Bool {
        reaches(date, snapshot) && snapshot.newestUnreadable.map { $0 < date } != false
    }

    private func reaches(_ date: Date, _ snapshot: FeedSnapshot) -> Bool {
        !snapshot.hasMore || snapshot.rows.last.map { $0.bookedAt < date } == true
    }
}
