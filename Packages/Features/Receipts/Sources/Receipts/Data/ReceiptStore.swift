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
        date = receipt.details.date
        addedAt = receipt.addedAt
        hasPicture = receipt.hasPicture
        self.isUnsent = isUnsent
    }

    func update(from receipt: Receipt) {
        transactionID = receipt.transactionID
        merchant = receipt.details.merchant
        totalMinor = receipt.details.total?.minorUnits
        currency = receipt.details.total?.currency.rawValue
        date = receipt.details.date
    }

    var receipt: Receipt {
        let total = totalMinor.flatMap { minor in
            currency.flatMap(Currency.init(rawValue:)).map { Money(minorUnits: minor, currency: $0) }
        }
        return Receipt(
            id: id, transactionID: transactionID,
            details: ReceiptDetails(merchant: merchant, total: total, date: date), addedAt: addedAt,
            hasPicture: hasPicture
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
        try open().fetch(FetchDescriptor<ReceiptRecord>(
            predicate: #Predicate { !$0.isRemoved }, sortBy: [SortDescriptor(\.addedAt, order: .reverse)]
        )).map(\.receipt)
    }

    func add(_ receipt: Receipt, jpeg: Data) throws {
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
        try change(id) { $0.isRemoved = true }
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

    private func change(_ id: UUID, _ work: (ReceiptRecord) -> Void) throws {
        let context = try open()
        guard let record = try record(id), !record.isRemoved else { throw AppError.notFound }
        work(record)
        try save(context)
    }

    fileprivate func record(_ id: UUID) throws -> ReceiptRecord? {
        try open().fetch(FetchDescriptor<ReceiptRecord>(predicate: #Predicate { $0.id == id })).first
    }

    fileprivate func save(_ context: ModelContext) throws {
        do {
            try context.save()
        } catch {
            context.rollback()
            throw error
        }
    }

    fileprivate func open() throws -> ModelContext {
        if let context { return context }
        let configuration = isInMemory
            ? ModelConfiguration(isStoredInMemoryOnly: true)
            : ModelConfiguration(url: folder.appending(path: "receipts.store"))
        let new = ModelContext(try ModelContainer(
            for: Schema(versionedSchema: ReceiptsSchemaV1.self), migrationPlan: ReceiptsMigrationPlan.self,
            configurations: configuration
        ))
        let kept = try new.fetch(FetchDescriptor<ReceiptRecord>(predicate: #Predicate { !$0.isRemoved }))
        files.deleteAll(except: Set(kept.map(\.id)))
        context = new
        return new
    }
}

/// What the sync needs.
extension LocalReceiptsRepository {
    /// Takes over the server's list. A receipt with a change that was not sent stays as it is, and one whose picture is
    /// on this phone is never removed because of the server: the picture is the only copy.
    ///
    /// - Parameter ids: Everything the server has, also what this version of the app cannot read.
    func merge(_ receipts: [Receipt], ids: Set<UUID>) throws {
        let context = try open()
        let records = try context.fetch(FetchDescriptor<ReceiptRecord>())
        for record in records where !record.isUnsent && !record.isRemoved && !record.hasPicture {
            if !ids.contains(record.id) { context.delete(record) }
        }
        let known = Dictionary(uniqueKeysWithValues: records.map { ($0.id, $0) })
        for receipt in receipts {
            guard let record = known[receipt.id] else {
                context.insert(ReceiptRecord(receipt, isUnsent: false))
                continue
            }
            if !record.isUnsent, !record.isRemoved { record.update(from: receipt) }
        }
        try save(context)
    }

    /// The server has `value`, or has refused it for good. Nil is a removal. A newer change stays unsent.
    func markSent(_ id: UUID, _ value: ReceiptValueDTO?) throws {
        guard let record = try record(id) else { return }
        let context = try open()
        if value == nil {
            context.delete(record)
        } else if ReceiptValueDTO(record.receipt) == value {
            record.isUnsent = false
        }
        try save(context)
    }
}
