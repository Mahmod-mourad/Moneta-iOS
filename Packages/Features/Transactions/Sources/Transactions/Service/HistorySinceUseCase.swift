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
            let isDone = try await loadPages(back: date, &pages)
            snapshot = await repository.cached()
            if isDone { break }
        }
        return HistorySince(rows: snapshot.rows, isComplete: isComplete(date, snapshot), isStale: isStale)
    }

    /// Pages back past the date without reading the saved list, which gets longer with every page.
    /// Returns true when there is no point in trying again.
    private func loadPages(back date: Date, _ pages: inout Int) async throws -> Bool {
        while pages < mostPages {
            try Task.checkCancellation()
            do {
                pages += 1
                let reach = try await repository.backfill()
                if !reach.hasMore { return true }
                if let oldest = reach.oldest, oldest < date { return false }
            } catch {
                try Task.checkCancellation()
                return true
            }
        }
        return true
    }

    private func isComplete(_ date: Date, _ snapshot: FeedSnapshot) -> Bool {
        snapshot.isReadable && reaches(date, snapshot)
            && snapshot.newestUnreadable.map { $0 < date } != false
    }

    private func reaches(_ date: Date, _ snapshot: FeedSnapshot) -> Bool {
        !snapshot.hasMore || snapshot.rows.last.map { $0.bookedAt < date } == true
    }
}
