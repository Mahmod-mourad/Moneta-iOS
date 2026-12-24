import Core
import Foundation
import MonetaNetworking
import NetworkingBridge
import Sync

/// Notes, tags and categories, as the sync engine sees them.
struct AnnotationParticipant: SyncParticipant {
    static let name = "transaction-annotations"
    /// A document that changes on every try is a server fault, not a conflict.
    private static let mostTries = 3

    let client: APIClient
    let store: Task<TransactionStore?, Never>

    var collection: String { Self.name }

    func pull() async throws {
        let store = try await openStore()
        do {
            try await readChanges(into: store)
        } catch APIError.unexpectedStatus(410) {
            do { try await readEverything(into: store) } catch { throw APIErrorMapping.translate(error) }
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }

    func push(_ operation: SyncOperation) async throws -> SyncPushResult {
        guard let edit = try? JSONDecoder().decode(AnnotationEdit.self, from: operation.payload)
        else { return .refused }
        let store = try await openStore()
        for _ in 0..<Self.mostTries {
            let server = try await store.annotation(for: operation.documentID)
            switch edit.merged(into: server.annotation) {
            case .alreadyThere: return .sent
            case .needsDecision: return .needsDecision
            case let .send(new):
                do {
                    let saved = try await client.send(
                        AnnotationEndpoints.edit(operation.documentID, from: server, to: new, editID: operation.id)
                    )
                    try await store.save([saved.transactionId: saved.copy])
                    return .sent
                } catch APIError.conflict {
                    // Changed elsewhere, or by a try of ours whose answer was lost. Either way the merge decides.
                    try await pull()
                } catch let error as APIError where error.isFinal {
                    return .refused
                } catch {
                    throw APIErrorMapping.translate(error)
                }
            }
        }
        throw AppError.unknown
    }

    private func readChanges(into store: TransactionStore) async throws {
        var hasMore = true
        while hasMore {
            try Task.checkCancellation()
            let cursor = try await store.annotationCursor()
            let page = try await client.send(AnnotationEndpoints.changes(since: cursor))
            let copies = Dictionary(page.items.map { ($0.transactionId, $0.copy) }) { _, last in last }
            try await store.save(copies, cursor: page.cursor)
            // A cursor that stands still would ask for the same page for ever.
            hasMore = page.hasMore && page.cursor != cursor
        }
    }

    /// For when the server no longer knows how far this phone had read. The old copies stay until all the new ones are
    /// here: if the connection drops half way, nothing disappears from the screen.
    private func readEverything(into store: TransactionStore) async throws {
        var copies: [String: ServerAnnotation] = [:]
        var cursor: String?
        var hasMore = true
        while hasMore {
            try Task.checkCancellation()
            let page = try await client.send(AnnotationEndpoints.changes(since: cursor))
            for item in page.items { copies[item.transactionId] = item.copy }
            hasMore = page.hasMore && page.cursor != cursor
            cursor = page.cursor
        }
        try await store.replaceAnnotations(with: copies, cursor: cursor)
    }

    private func openStore() async throws -> TransactionStore {
        guard let store = await store.value else { throw AppError.unknown }
        return store
    }
}

private extension APIError {
    /// The server understood the edit and will never take it.
    var isFinal: Bool {
        switch self {
        case .validation, .notFound, .forbidden, .invalidRequest: true
        default: false
        }
    }
}
