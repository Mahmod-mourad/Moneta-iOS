import Foundation
import SwiftData

/// The only code that touches the saved transactions. Records never leave this actor.
@ModelActor
actor TransactionStore {
    func rows() throws -> [Transaction] {
        try modelContext.fetch(FetchDescriptor<TransactionRecord>()).compactMap(\.transaction)
    }

    func rows(accountID: String) throws -> [Transaction] {
        try records(accountID: accountID).compactMap(\.transaction)
    }

    func windows() throws -> [FeedWindow] {
        try modelContext.fetch(FetchDescriptor<FeedWindowRecord>()).map(\.window)
    }

    /// Both in one call, so that a refresh in between cannot pair old windows with new rows.
    func contents() throws -> (rows: [Transaction], windows: [FeedWindow]) {
        try (rows(), windows())
    }

    /// Takes in a freshly fetched first page. Reading and writing happen in one actor call, so
    /// nothing can change the window in between.
    func refresh(accountID: String, with page: TransactionPage) throws {
        let change = Feed.refreshing(
            accountID: accountID,
            window: try window(accountID: accountID),
            saved: try rows(accountID: accountID),
            with: page
        )
        try apply(change, rows: page.items)
    }

    /// Takes in an older page, unless the window moved while it was on its way: then the page
    /// no longer joins the saved rows and is dropped.
    func append(_ page: TransactionPage, accountID: String, after cursor: String) throws {
        guard let window = try window(accountID: accountID), window.nextCursor == cursor else { return }
        try apply(Feed.appending(page, to: window), rows: page.items)
    }

    /// Forgets accounts the person no longer has, so they cannot hold the list back.
    func keepOnly(accountIDs: Set<String>) throws {
        for window in try windows() where !accountIDs.contains(window.accountID) {
            for record in try records(accountID: window.accountID) { modelContext.delete(record) }
            let id = window.accountID
            try modelContext.delete(model: FeedWindowRecord.self, where: #Predicate { $0.accountID == id })
        }
        try modelContext.save()
    }

    private func window(accountID: String) throws -> FeedWindow? {
        try windows().first { $0.accountID == accountID }
    }

    private func apply(_ change: FeedChange, rows: [Transaction]) throws {
        let accountID = change.window.accountID
        if !change.delete.isEmpty {
            for record in try records(accountID: accountID) where change.delete.contains(record.id) {
                modelContext.delete(record)
            }
        }
        insert(rows)
        modelContext.insert(FeedWindowRecord(change.window))
        try modelContext.save()
    }

    func erase() throws {
        for record in try modelContext.fetch(FetchDescriptor<TransactionRecord>()) { modelContext.delete(record) }
        for record in try modelContext.fetch(FetchDescriptor<FeedWindowRecord>()) { modelContext.delete(record) }
        try replaceAnnotations(with: [:], cursor: nil)
    }

    private func records(accountID: String) throws -> [TransactionRecord] {
        try modelContext.fetch(FetchDescriptor<TransactionRecord>(
            predicate: #Predicate { $0.accountID == accountID }
        ))
    }

    private func insert(_ rows: [Transaction]) {
        for row in rows {
            guard let minor = row.amount.minorUnits else { continue }
            modelContext.insert(TransactionRecord(row, amountMinor: minor))
        }
    }
}
