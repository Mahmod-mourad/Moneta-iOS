import Core
import Foundation
import MonetaNetworking
import NetworkingBridge
import Sync

/// One change of a budget as it waits in the queue. Amounts are kept in cents, never as a floating point number.
struct BudgetEdit: Codable, Equatable, Sendable {
    /// Nil removes the budget.
    private var limitMinor: Int64?
    private var currency: Currency?
    private var warnAt: Int?

    init(_ budget: Budget?) {
        limitMinor = budget?.limit.minorUnits
        currency = budget?.limit.currency
        warnAt = budget?.warnAt
    }

    func budget(for category: String) -> Budget? {
        guard let limitMinor, let currency, let warnAt else { return nil }
        return Budget(category: category, limit: Money(minorUnits: limitMinor, currency: currency), warnAt: warnAt)
    }
}

/// Budgets, as the sync engine sees them.
///
/// A budget is one number that the person can see and change back, so the last change that arrives wins and nobody is
/// asked. A note is different, see ADR 026.
struct BudgetParticipant: SyncParticipant {
    static let name = "budgets"
    private static let mostTries = 3

    let client: APIClient
    let store: Task<BudgetStore?, Never>

    var collection: String { Self.name }

    /// Also called outside of a sync run, by the export and at the first start.
    func pull() async throws {
        let store = try await openStore()
        do {
            for _ in 0..<Self.mostTries {
                let saves = await store.saves
                let copies = try await client.send(BudgetEndpoints.list).items.map(\.copy)
                if try await store.replace(with: copies, askedAt: saves) { return }
            }
        } catch let error as APIError {
            throw APIErrorMapping.translate(error)
        }
        throw AppError.unknown
    }

    func push(_ operation: SyncOperation) async throws -> SyncPushResult {
        guard let edit = try? JSONDecoder().decode(BudgetEdit.self, from: operation.payload) else { return .refused }
        let wanted = edit.budget(for: operation.documentID)
        let store = try await openStore()
        for _ in 0..<Self.mostTries {
            let server = try await store.copy(of: operation.documentID)
            // An earlier try got through and only its answer was lost.
            if server.isReadable, server.budget == wanted { return .sent }
            do {
                let saved = try await client.send(BudgetEndpoints.put(
                    wanted, for: operation.documentID, over: server.version, editID: operation.id
                ))
                try await store.save(saved.copy)
                return .sent
            } catch APIError.conflict {
                try await pull()
            } catch APIError.validation, APIError.notFound, APIError.forbidden, APIError.invalidRequest {
                return .refused
            } catch let error as APIError {
                throw APIErrorMapping.translate(error)
            }
        }
        throw AppError.unknown
    }

    private func openStore() async throws -> BudgetStore {
        guard let store = await store.value else { throw AppError.unknown }
        return store
    }
}
