import Core
import Foundation
import Sync

/// The server's copies from the store, with the unsent changes from the sync queue on top.
struct SyncedBudgetsRepository: BudgetsRepository {
    let store: Task<BudgetStore?, Never>
    let sync: SyncEngine
    let participant: BudgetParticipant

    func all() async throws -> [SavedBudget] {
        // The changes first: one that is sent in between is then laid over a copy that already has it.
        let changes = try await sync.operations(in: BudgetParticipant.name)
        guard let store = await store.value else { throw AppError.unknown }
        var budgets: [String: SavedBudget] = [:]
        for copy in try await store.all() {
            budgets[copy.category] = copy.budget.map { SavedBudget(budget: $0, state: .synced) }
        }
        for change in changes {
            guard let edit = try? JSONDecoder().decode(BudgetEdit.self, from: change.payload) else { continue }
            let category = change.documentID
            let isStuck = change.state != .pending || budgets[category]?.state == .refused
            // A removal that was refused leaves the budget where it is, so that the person can see it and undo.
            let shown = edit.budget(for: category) ?? (isStuck ? budgets[category]?.budget : nil)
            budgets[category] = shown.map { SavedBudget(budget: $0, state: isStuck ? .refused : .pending) }
        }
        return budgets.values.sorted { $0.budget.category < $1.budget.category }
    }

    func missesUnreadable() async throws -> Bool {
        guard let store = await store.value else { throw AppError.unknown }
        return try await store.all().contains { !$0.isReadable }
    }

    func readForTheFirstTime() async throws {
        guard let store = await store.value else { throw AppError.unknown }
        if try await !store.wasRead() { try await participant.pull() }
    }

    func set(_ budget: Budget?, for category: String) async throws {
        let payload = try JSONEncoder().encode(BudgetEdit(budget))
        // The server did not take an older change, which would hold this one back.
        let refused = try await sync.operations(in: BudgetParticipant.name)
            .filter { $0.documentID == category && $0.state == .refused }
        if !refused.isEmpty { try await sync.discard(refused.map(\.id)) }
        try await sync.add([SyncEdit(collection: BudgetParticipant.name, documentID: category, payload: payload)])
    }

    func dropUnsent(for category: String) async throws {
        let ids = try await sync.operations(in: BudgetParticipant.name).filter { $0.documentID == category }.map(\.id)
        try await sync.discard(ids)
    }
}
