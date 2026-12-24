import Core
import Foundation
import os
import Sync

/// The server's copies from the store, with the unsent edits from the sync queue on top.
struct SyncedAnnotationsRepository: AnnotationsRepository {
    let store: Task<TransactionStore?, Never>
    let sync: SyncEngine
    let oldCategories: OldCategoryFile
    private let logger = AppLogger.make(category: "transactions")

    init(store: Task<TransactionStore?, Never>, sync: SyncEngine, oldCategories: OldCategoryFile) {
        self.store = store
        self.sync = sync
        self.oldCategories = oldCategories
    }

    func annotated(_ rows: [Transaction]) async -> [Transaction] {
        await oldCategories.move { try await sync.add($0) }
        let copies: [String: ServerAnnotation]
        let edits: [String: [SyncOperation]]
        do {
            // The edits first. An edit that is sent in between is then laid over a copy that already has it, which
            // changes nothing. The other way round it would be in neither.
            edits = Dictionary(grouping: try await sync.operations(in: AnnotationParticipant.name), by: \.documentID)
            copies = try await store.value?.annotations() ?? [:]
        } catch {
            logger.error("The notes, tags and categories could not be read")
            return rows
        }
        return rows.map { row in
            guard copies[row.id] != nil || edits[row.id] != nil else {
                // The person may have dropped what was laid over it before.
                var plain = row
                (plain.annotation, plain.syncState) = (Annotation(), .synced)
                return plain
            }
            var row = row
            let waiting = edits[row.id] ?? []
            row.annotation = Self.applying(waiting, to: copies[row.id]?.annotation ?? Annotation())
            row.syncState = waiting.isEmpty ? .synced
                : waiting.allSatisfy { $0.state == .pending } ? .pending : .needsAttention
            return row
        }
    }

    func current(for transactionID: String) async throws -> Annotation {
        Self.applying(try await edits(for: transactionID), to: try await copy(for: transactionID))
    }

    func save(_ edit: AnnotationEdit, for transactionID: String) async throws {
        try await sync.add([try Self.queued(edit, for: transactionID)])
    }

    func problem(for transactionID: String) async throws -> AnnotationProblem? {
        let operations = try await edits(for: transactionID)
        guard let stuck = operations.first(where: { $0.state != .pending }) else { return nil }
        let ids = operations.map(\.id)
        guard stuck.state == .needsDecision else { return AnnotationProblem(operationIDs: ids, kind: .refused) }
        let theirs = try await copy(for: transactionID)
        let mine = Self.joined(operations).applied(to: theirs)
        return AnnotationProblem(operationIDs: ids, kind: .conflict(mine: mine, theirs: theirs))
    }

    func resolve(
        _ problem: AnnotationProblem, for transactionID: String, keeping choice: AnnotationChoice
    ) async throws -> Bool {
        let operations = try await edits(for: transactionID).filter { problem.operationIDs.contains($0.id) }
        let ids = operations.map(\.id)
        let theirs = try await copy(for: transactionID)
        // A sync may have brought in another version while the person was choosing. They have to see it first.
        if case let .conflict(_, shown) = problem.kind, shown != theirs { return false }
        let edit = Self.joined(operations)
        let next: AnnotationEdit
        switch (problem.kind, choice) {
        case (.refused, .mine):
            // As it was, based on what the person saw when they wrote it. If someone else changed the same since, the
            // merge finds that and asks, because this question did not show the other version.
            try await sync.retry(ids)
            return true
        case (.refused, .theirs): next = AnnotationEdit(from: theirs, to: theirs)
        case (.conflict, .mine): next = edit.keepingMine(over: theirs)
        case (.conflict, .theirs): next = edit.keepingTheirs(over: theirs)
        }
        if next.isEmpty {
            try await sync.discard(ids)
        } else {
            try await sync.resolve(ids, with: try JSONEncoder().encode(next))
        }
        return true
    }

    static func queued(_ edit: AnnotationEdit, for transactionID: String) throws -> SyncEdit {
        SyncEdit(
            collection: AnnotationParticipant.name, documentID: transactionID, payload: try JSONEncoder().encode(edit)
        )
    }

    private func edits(for transactionID: String) async throws -> [SyncOperation] {
        try await sync.operations(in: AnnotationParticipant.name).filter { $0.documentID == transactionID }
    }

    private func copy(for transactionID: String) async throws -> Annotation {
        guard let store = await store.value else { throw AppError.unknown }
        return try await store.annotation(for: transactionID).annotation
    }

    private static func edit(in operation: SyncOperation) -> AnnotationEdit? {
        try? JSONDecoder().decode(AnnotationEdit.self, from: operation.payload)
    }

    private static func joined(_ operations: [SyncOperation]) -> AnnotationEdit {
        AnnotationEdit(joining: operations.compactMap(edit(in:)))
    }

    private static func applying(_ operations: [SyncOperation], to annotation: Annotation) -> Annotation {
        operations.compactMap(edit(in:)).reduce(annotation) { $1.applied(to: $0) }
    }
}
