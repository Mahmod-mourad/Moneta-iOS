import Foundation

struct ClosureLedgerRepository: LedgerRepository {
    let history: @Sendable (Date) async throws -> InsightsHistory
    let directory: @Sendable () async throws -> [InsightsAccount]

    func ledger(since date: Date) async throws -> Ledger {
        let history = try await history(date)
        let entries = history.transactions.map {
            LedgerEntry(
                id: $0.id, accountID: $0.accountID, bookedAt: $0.bookedAt,
                merchant: $0.merchant, category: $0.category, amount: $0.amount
            )
        }
        return Ledger(entries: entries, isComplete: history.isComplete, isStale: history.isStale)
    }

    func accounts() async throws -> [LedgerAccount] {
        try await directory().map { LedgerAccount(id: $0.id, name: $0.name) }
    }
}
