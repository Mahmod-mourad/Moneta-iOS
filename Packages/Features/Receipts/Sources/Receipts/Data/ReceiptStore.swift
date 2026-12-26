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
    /// `2026-12-05`. Not a moment, which would be another day in another time zone.
    var day: String?
    var addedAt: Date
    var hasPicture: Bool
    /// The server does not have the last change yet, so what it says about this receipt is older.
    var isUnsent: Bool
    /// Deleted here, and kept without its picture until the server knows. Otherwise the next pull brings it back.
    var isRemoved = false

    init(_ receipt: Receipt, isUnsent: Bool) {
        id = receipt.id
        transactionID = receipt.transactionID
        merchant = receipt.details.merchant
        totalMinor = receipt.details.total?.minorUnits
        currency = receipt.details.total?.currency.rawValue
        day = receipt.details.day?.text
        addedAt = receipt.addedAt
        hasPicture = receipt.hasPicture
        self.isUnsent = isUnsent
    }

    func update(from receipt: Receipt) {
        transactionID = receipt.transactionID
        merchant = receipt.details.merchant
        totalMinor = receipt.details.total?.minorUnits
        currency = receipt.details.total?.currency.rawValue
        day = receipt.details.day?.text
    }

    var receipt: Receipt {
        let total = totalMinor.flatMap { minor in
            currency.flatMap(Currency.init(rawValue:)).map { Money(minorUnits: minor, currency: $0) }
        }
        return Receipt(
            id: id, transactionID: transactionID,
            details: ReceiptDetails(merchant: merchant, total: total, day: day.flatMap(ReceiptDay.init)),
            addedAt: addedAt, hasPicture: hasPicture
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
    private let folder: URL?
    private var context: ModelContext?
    private var files: ReceiptFiles? { folder.map { ReceiptFiles(folder: $0.appending(path: "receipts")) } }

    /// - Parameter folder: The person's folder. Without one nothing can be added: a receipt that is gone at the next
    ///   start, because it was only in memory, must not look kept.
    init(folder: URL?) { self.folder = folder }

    func all() throws -> [Receipt] {
        try open().fetch(FetchDescriptor<ReceiptRecord>(
            predicate: #Predicate { !$0.isRemoved }, sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )).map(\.receipt)
    }

    func add(_ receipt: Receipt, jpeg: Data) throws {
        guard let files else { throw ReceiptProblem.nowhereToKeep }
        let context = try open()
        try files.write(jpeg, id: receipt.id)
        context.insert(ReceiptRecord(receipt, isUnsent: true))
        do {
            try context.save()
        } catch {
            context.rollback()
            try? files.delete(receipt.id)
            throw error
        }
    }

    func link(_ id: UUID, to transactionID: String?) throws {
        try change(id) { record in
            record.transactionID = transactionID
            record.isUnsent = true
        }
    }

    /// The row first: a picture without a row is cleaned up later, a row without a picture would stay broken.
    func delete(_ id: UUID) throws {
        try change(id) { record in
            record.isRemoved = true
            // The server only has to know that it is gone.
            (record.merchant, record.totalMinor, record.currency) = ("", nil, nil)
            (record.day, record.transactionID) = (nil, nil)
        }
        do {
            try files?.delete(id)
        } catch {
            AppLogger.make(category: "receipts").error("The picture of a deleted receipt is removed at the next start")
        }
    }

    func image(_ id: UUID, pixels: Int) throws -> CGImage {
        guard let files else { throw ReceiptProblem.unreadableImage }
        return try files.image(id, pixels: pixels)
    }

    /// Also when nothing was opened yet. The files go even if the rows cannot be read.
    func erase() {
        do {
            let context = try open()
            try context.delete(model: ReceiptRecord.self)
            try context.save()
        } catch {
            AppLogger.make(category: "receipts").error("The receipts could not be erased")
        }
        files?.deleteAll(except: [])
    }

    private func change(_ id: UUID, _ work: (ReceiptRecord) -> Void) throws {
        let context = try open()
        guard let record = try record(id), !record.isRemoved else { throw AppError.notFound }
        work(record)
        try save(context)
    }

    func record(_ id: UUID) throws -> ReceiptRecord? {
        try open().fetch(FetchDescriptor<ReceiptRecord>(predicate: #Predicate { $0.id == id })).first
    }

    func save(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    func open() throws -> ModelContext {
        if let context { return context }
        let configuration = folder.map { ModelConfiguration(url: $0.appending(path: "receipts.store")) }
            ?? ModelConfiguration(isStoredInMemoryOnly: true)
        let new = ModelContext(try ModelContainer(
            for: Schema(versionedSchema: ReceiptsSchemaV1.self), migrationPlan: ReceiptsMigrationPlan.self,
            configurations: configuration
        ))
        let kept = try new.fetch(FetchDescriptor<ReceiptRecord>(predicate: #Predicate { !$0.isRemoved }))
        files?.deleteAll(except: Set(kept.map(\.id)))
        context = new
        return new
    }
}
