import Core
import CoreGraphics
import Foundation
import MonetaNetworking
import NetworkingBridge
import Sync

/// The receipts on this phone, and what they say also on the server. The pictures stay here.
struct SyncedReceiptsRepository: ReceiptsRepository {
    let local: LocalReceiptsRepository
    let sync: SyncEngine

    func all() async throws -> [Receipt] { try await local.all() }

    func add(_ receipt: Receipt, jpeg: Data) async throws {
        try await local.add(receipt, jpeg: jpeg)
        await send(receipt.id)
    }

    func link(_ id: UUID, to transactionID: String?) async throws {
        try await local.link(id, to: transactionID)
        await send(id)
    }

    func delete(_ id: UUID) async throws {
        try await local.delete(id)
        await send(id)
    }

    func image(_ id: UUID, pixels: Int) async throws -> CGImage { try await local.image(id, pixels: pixels) }

    /// The queue is erased with the session.
    func erase() async { await local.erase() }

    /// Changes that never got into the queue, because the app was stopped or the queue could not be written.
    func sendWhatWasMissed() async {
        do {
            // A refused one is tried once more: nobody can change a deleted receipt, so nothing else would send it.
            let queued = Set(
                try await sync.operations(in: ReceiptParticipant.name)
                    .filter { $0.state != .refused }.map(\.documentID)
            )
            for id in try await local.unsentIDs() where !queued.contains(Self.name(id)) { await send(id) }
        } catch {
            AppLogger.make(category: "receipts").error("Unsent receipts could not be looked for")
        }
    }

    /// The queue only says which receipt changed, and what it says is read when it is sent. The change is already kept
    /// on this phone, so a queue that cannot be written is not the person's problem: the next start tries again.
    private func send(_ id: UUID) async {
        do {
            // The server did not take an older version, which would hold this one back.
            let refused = try await sync.operations(in: ReceiptParticipant.name)
                .filter { $0.documentID == Self.name(id) && $0.state == .refused }
            if !refused.isEmpty { try await sync.discard(refused.map(\.id)) }
            try await sync.add([
                SyncEdit(collection: ReceiptParticipant.name, documentID: Self.name(id), payload: Data())
            ])
        } catch {
            AppLogger.make(category: "receipts").error("A change of a receipt waits for the next start")
        }
    }

    private static func name(_ id: UUID) -> String { id.uuidString.lowercased() }
}

/// What receipts say, as the sync engine sees it. The last change wins, as with a budget: the picture is at hand to
/// check it, and nothing is computed from it.
struct ReceiptParticipant: SyncParticipant {
    static let name = "receipts"

    let client: APIClient
    let local: LocalReceiptsRepository

    var collection: String { Self.name }

    func pull() async throws {
        do {
            let items = try await client.send(ReceiptEndpoints.list).items
            try await local.merge(items.compactMap { $0.value.receipt(id: $0.id) }, ids: Set(items.map(\.id)))
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }

    func push(_ operation: SyncOperation) async throws -> SyncPushResult {
        do {
            // Nothing is left when an earlier change of the same receipt took everything with it.
            guard let id = UUID(uuidString: operation.documentID), let change = try await local.unsent(id)
            else { return .sent }
            do {
                switch change {
                case let .value(value):
                    _ = try await client.send(ReceiptEndpoints.put(value, id: operation.documentID))
                case .removal: _ = try await client.send(ReceiptEndpoints.delete(id: operation.documentID))
                }
            } catch APIError.unexpectedStatus(410) {
                // Deleted on another phone. A picture here stays until the person deletes it here.
            } catch APIError.notFound where change == .removal {
                // It is gone, which is what was wanted.
            } catch APIError.validation, APIError.notFound, APIError.forbidden, APIError.invalidRequest {
                // It stays marked as unsent, or the next pull would undo it. The next change or the next start sends it again.
                AppLogger.make(category: "receipts").error("The server does not take a receipt")
                return .refused
            }
            try await local.markSent(id, change)
            return .sent
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }
}
