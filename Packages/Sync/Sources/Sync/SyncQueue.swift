import Foundation
import SwiftData

@Model
final class SyncOperationRecord {
    #Unique<SyncOperationRecord>([\.id])

    var id: UUID
    var collection: String
    var documentID: String
    var payload: Data
    /// The order in which the edits were made.
    var position: Int
    var createdAt: Date
    var attempts: Int
    var state: String

    init(_ edit: SyncEdit, position: Int, createdAt: Date) {
        id = UUID()
        collection = edit.collection
        documentID = edit.documentID
        payload = edit.payload
        self.position = position
        self.createdAt = createdAt
        attempts = 0
        state = SyncOperation.State.pending.rawValue
    }

    var operation: SyncOperation {
        SyncOperation(
            id: id, collection: collection, documentID: documentID, payload: payload, attempts: attempts,
            state: SyncOperation.State(rawValue: state) ?? .refused
        )
    }
}

/// An edit before it is in the queue.
public struct SyncEdit: Equatable, Sendable {
    public let collection: String
    public let documentID: String
    public let payload: Data

    public init(collection: String, documentID: String, payload: Data) {
        self.collection = collection
        self.documentID = documentID
        self.payload = payload
    }
}

enum SyncSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [SyncOperationRecord.self] }
}

enum SyncMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [SyncSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// The edits that still have to reach the server, in the order they were made. Records never leave this actor.
@ModelActor
actor SyncQueue {
    /// Nil keeps the queue in memory. A file that cannot be opened is an error and is never deleted: unlike a
    /// cache, it holds edits that exist nowhere else.
    static func open(url: URL?) throws -> SyncQueue {
        let configuration = url.map { ModelConfiguration(url: $0) } ?? ModelConfiguration(isStoredInMemoryOnly: true)
        if let folder = url?.deletingLastPathComponent() {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        return SyncQueue(modelContainer: try ModelContainer(
            for: Schema(versionedSchema: SyncSchemaV1.self),
            migrationPlan: SyncMigrationPlan.self,
            configurations: configuration
        ))
    }

    func all() throws -> [SyncOperation] {
        try records().map(\.operation)
    }

    /// All of them or none.
    func add(_ edits: [SyncEdit], at date: Date) throws {
        var position = (try records().last?.position ?? 0) + 1
        for edit in edits {
            modelContext.insert(SyncOperationRecord(edit, position: position, createdAt: date))
            position += 1
        }
        try save()
    }

    func countAttempt(_ id: UUID) throws {
        for record in try records(id) { record.attempts += 1 }
        try save()
    }

    func set(_ state: SyncOperation.State, for id: UUID) throws {
        for record in try records(id) { record.state = state.rawValue }
        try save()
    }

    /// Puts one edit in the place of several, at the position of the first. In one save, so none is lost in between.
    /// It gets a new id: the server may know the old one from a try whose answer was lost, and would not take this one.
    func join(_ ids: [UUID], into payload: Data) throws {
        let joined = try records().filter { ids.contains($0.id) }
        guard let first = joined.first else { return }
        first.id = UUID()
        (first.payload, first.state, first.attempts) = (payload, SyncOperation.State.pending.rawValue, 0)
        for record in joined.dropFirst() { modelContext.delete(record) }
        try save()
    }

    func remove(_ ids: [UUID]) throws {
        for record in try records() where ids.contains(record.id) { modelContext.delete(record) }
        try save()
    }

    func erase() throws {
        for record in try records() { modelContext.delete(record) }
        try save()
    }

    /// A change that could not be written must not look as if it was.
    private func save() throws {
        do {
            try modelContext.save()
        } catch {
            modelContext.rollback()
            throw error
        }
    }

    private func records() throws -> [SyncOperationRecord] {
        try modelContext.fetch(FetchDescriptor(sortBy: [SortDescriptor(\.position)]))
    }

    private func records(_ id: UUID) throws -> [SyncOperationRecord] {
        try modelContext.fetch(FetchDescriptor(predicate: #Predicate { $0.id == id }))
    }
}
