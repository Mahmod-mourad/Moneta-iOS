import Foundation
import SwiftData

/// The server's copy of what the person added to a transaction. An unsent edit is not here but in the sync queue.
@Model
final class AnnotationRecord {
    #Unique<AnnotationRecord>([\.transactionID])

    var transactionID: String
    var note: String
    var tags: [String]
    var category: String?
    var version: Int

    init(transactionID: String, _ copy: ServerAnnotation) {
        self.transactionID = transactionID
        note = copy.annotation.note
        tags = copy.annotation.tags
        category = copy.annotation.category
        version = copy.version
    }

    var copy: ServerAnnotation {
        ServerAnnotation(annotation: Annotation(note: note, tags: tags, category: category), version: version)
    }
}

/// One row: up to where the server's changes were read. In the same file as the copies, so that they are lost together.
@Model
final class AnnotationCursorRecord {
    var cursor: String

    init(cursor: String) {
        self.cursor = cursor
    }
}

enum TransactionsSchemaV2: VersionedSchema {
    static let versionIdentifier = Schema.Version(2, 0, 0)
    static var models: [any PersistentModel.Type] {
        TransactionsSchemaV1.models + [AnnotationRecord.self, AnnotationCursorRecord.self]
    }
}

extension TransactionStore {
    func annotation(for transactionID: String) throws -> ServerAnnotation {
        try modelContext.fetch(FetchDescriptor<AnnotationRecord>(
            predicate: #Predicate { $0.transactionID == transactionID }
        )).first?.copy ?? .untouched
    }

    func annotations() throws -> [String: ServerAnnotation] {
        let records = try modelContext.fetch(FetchDescriptor<AnnotationRecord>())
        return Dictionary(records.map { ($0.transactionID, $0.copy) }) { _, last in last }
    }

    func annotationCursor() throws -> String? {
        try modelContext.fetch(FetchDescriptor<AnnotationCursorRecord>()).first?.cursor
    }

    /// The copies and the cursor in one save. A cursor ahead of its copies would skip them for ever.
    func save(_ copies: [String: ServerAnnotation], cursor: String? = nil) throws {
        for (id, copy) in copies { modelContext.insert(AnnotationRecord(transactionID: id, copy)) }
        if let cursor {
            for record in try modelContext.fetch(FetchDescriptor<AnnotationCursorRecord>()) {
                modelContext.delete(record)
            }
            modelContext.insert(AnnotationCursorRecord(cursor: cursor))
        }
        try modelContext.save()
    }

    /// After everything was read again from the start, or to forget it all.
    func replaceAnnotations(with copies: [String: ServerAnnotation], cursor: String?) throws {
        for record in try modelContext.fetch(FetchDescriptor<AnnotationRecord>())
            where copies[record.transactionID] == nil { modelContext.delete(record) }
        for record in try modelContext.fetch(FetchDescriptor<AnnotationCursorRecord>()) { modelContext.delete(record) }
        try save(copies, cursor: cursor)
    }
}
