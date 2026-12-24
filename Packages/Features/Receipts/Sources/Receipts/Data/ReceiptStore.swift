import Core
import CoreGraphics
import Foundation
import SwiftData

@Model
final class ReceiptRecord {
    #Unique<ReceiptRecord>([\.id])
    #Index<ReceiptRecord>([\.transactionID])

    var id: UUID
    var transactionID: String?
    var merchant: String
    var totalMinor: Int64?
    var currency: String?
    var date: Date?
    var addedAt: Date

    init(_ receipt: Receipt) {
        id = receipt.id
        transactionID = receipt.transactionID
        merchant = receipt.details.merchant
        totalMinor = receipt.details.total?.minorUnits
        currency = receipt.details.total?.currency.rawValue
        date = receipt.details.date
        addedAt = receipt.addedAt
    }

    var receipt: Receipt {
        let total = totalMinor.flatMap { minor in
            currency.flatMap(Currency.init(rawValue:)).map { Money(minorUnits: minor, currency: $0) }
        }
        return Receipt(
            id: id, transactionID: transactionID,
            details: ReceiptDetails(merchant: merchant, total: total, date: date), addedAt: addedAt
        )
    }
}

enum ReceiptsSchemaV1: VersionedSchema {
    static let versionIdentifier = Schema.Version(1, 0, 0)
    static var models: [any PersistentModel.Type] { [ReceiptRecord.self] }
}

enum ReceiptsMigrationPlan: SchemaMigrationPlan {
    static var schemas: [any VersionedSchema.Type] { [ReceiptsSchemaV1.self] }
    static var stages: [MigrationStage] { [] }
}

/// The rows and their picture files. Both are changed inside one actor, so a clean-up never meets half an addition.
///
/// This is the only copy. A store that cannot be opened is reported and never reset, unlike the caches.
actor LocalReceiptsRepository: ReceiptsRepository {
    private let folder: URL
    private let isInMemory: Bool
    private var context: ModelContext?
    private var files: ReceiptFiles { ReceiptFiles(folder: folder.appending(path: "receipts")) }

    /// - Parameter folder: The person's folder. Nil keeps the rows in memory and the pictures in a temporary folder.
    init(folder: URL?) {
        isInMemory = folder == nil
        self.folder = folder ?? .temporaryDirectory.appending(path: "receipts-\(UUID().uuidString)")
    }

    func all() throws -> [Receipt] {
        try open().fetch(FetchDescriptor<ReceiptRecord>(sortBy: [SortDescriptor(\.addedAt, order: .reverse)]))
            .map(\.receipt)
    }

    func add(_ receipt: Receipt, jpeg: Data) throws {
        let context = try open()
        try files.write(jpeg, id: receipt.id)
        context.insert(ReceiptRecord(receipt))
        do {
            try context.save()
        } catch {
            context.rollback()
            try? files.delete(receipt.id)
            throw error
        }
    }

    func link(_ id: UUID, to transactionID: String?) throws {
        try change(id) { _, record in record.transactionID = transactionID }
    }

    /// The row first: a picture without a row is cleaned up later, a row without a picture would stay broken.
    func delete(_ id: UUID) throws {
        try change(id) { context, record in context.delete(record) }
        do {
            try files.delete(id)
        } catch {
            AppLogger.make(category: "receipts").error("The picture of a deleted receipt is removed at the next start")
        }
    }

    func image(_ id: UUID, pixels: Int) throws -> CGImage { try files.image(id, pixels: pixels) }

    func erase() {
        if let context {
            do {
                try context.delete(model: ReceiptRecord.self)
                try context.save()
            } catch {
                AppLogger.make(category: "receipts").error("The receipts could not be erased")
            }
        }
        files.deleteAll(except: [])
    }

    private func change(_ id: UUID, _ work: (ModelContext, ReceiptRecord) -> Void) throws {
        let context = try open()
        let found = try context.fetch(FetchDescriptor<ReceiptRecord>(predicate: #Predicate { $0.id == id }))
        guard let record = found.first else { throw AppError.notFound }
        work(context, record)
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    private func open() throws -> ModelContext {
        if let context { return context }
        let configuration = isInMemory
            ? ModelConfiguration(isStoredInMemoryOnly: true)
            : ModelConfiguration(url: folder.appending(path: "receipts.store"))
        let new = ModelContext(try ModelContainer(
            for: Schema(versionedSchema: ReceiptsSchemaV1.self), migrationPlan: ReceiptsMigrationPlan.self,
            configurations: configuration
        ))
        let ids = try new.fetch(FetchDescriptor<ReceiptRecord>()).map(\.id)
        files.deleteAll(except: Set(ids))
        context = new
        return new
    }
}
