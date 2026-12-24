import Core
import CoreGraphics
import Foundation
import MonetaNetworking
import NetworkingBridge
import Sync

/// One change as it waits in the queue. Without a value the receipt was deleted.
struct ReceiptEdit: Codable, Equatable, Sendable {
    let value: ReceiptValueDTO?
}

/// The receipts on this phone, and what they say also on the server. The pictures stay here.
struct SyncedReceiptsRepository: ReceiptsRepository {
    let local: LocalReceiptsRepository
    let sync: SyncEngine

    func all() async throws -> [Receipt] { try await local.all() }

    func add(_ receipt: Receipt, jpeg: Data) async throws {
        try await local.add(receipt, jpeg: jpeg)
        await send(receipt.id, ReceiptEdit(value: ReceiptValueDTO(receipt)))
    }

    func link(_ id: UUID, to transactionID: String?) async throws {
        try await local.link(id, to: transactionID)
        guard let receipt = try await local.all().first(where: { $0.id == id }) else { return }
        await send(id, ReceiptEdit(value: ReceiptValueDTO(receipt)))
    }

    func delete(_ id: UUID) async throws {
        try await local.delete(id)
        await send(id, ReceiptEdit(value: nil))
    }

    func image(_ id: UUID, pixels: Int) async throws -> CGImage { try await local.image(id, pixels: pixels) }

    /// The queue is erased with the session.
    func erase() async { await local.erase() }

    /// The change is already kept on this phone, so a queue that cannot be written is not the person's problem.
    private func send(_ id: UUID, _ edit: ReceiptEdit) async {
        do {
            let payload = try JSONEncoder().encode(edit)
            try await sync.add([
                SyncEdit(collection: ReceiptParticipant.name, documentID: id.uuidString.lowercased(), payload: payload)
            ])
        } catch {
            AppLogger.make(category: "receipts").error("A change of a receipt will not be synced")
        }
    }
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
        guard let id = UUID(uuidString: operation.documentID),
              let edit = try? JSONDecoder().decode(ReceiptEdit.self, from: operation.payload) else { return .sent }
        do {
            do {
                if let value = edit.value {
                    _ = try await client.send(ReceiptEndpoints.put(value, id: operation.documentID))
                } else {
                    _ = try await client.send(ReceiptEndpoints.delete(id: operation.documentID))
                }
            } catch APIError.unexpectedStatus(410) {
                // Deleted on another phone. A picture here stays until the person deletes it here.
            } catch APIError.validation, APIError.notFound, APIError.forbidden, APIError.invalidRequest {
                // Nothing the person could do about it, and the receipt itself is safe on this phone.
                AppLogger.make(category: "receipts").error("The server does not take a receipt")
            }
            try await local.markSent(id, edit.value)
            return .sent
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }
}
