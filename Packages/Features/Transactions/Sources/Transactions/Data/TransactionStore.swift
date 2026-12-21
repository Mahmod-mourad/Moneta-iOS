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

    /// Writes rows. A row with a saved id is updated, not doubled.
    func save(_ rows: [Transaction]) throws {
        insert(rows)
        try modelContext.save()
    }

    func apply(_ change: FeedChange, rows: [Transaction]) throws {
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
        try modelContext.save()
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
