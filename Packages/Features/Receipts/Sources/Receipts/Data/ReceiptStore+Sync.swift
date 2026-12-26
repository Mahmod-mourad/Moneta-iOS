import Foundation
import SwiftData

enum UnsentReceipt: Equatable, Sendable {
    case value(ReceiptValueDTO)
    case removal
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

    /// What the server does not have yet. Read when it is sent, so an older change can never replace a newer one.
    func unsent(_ id: UUID) throws -> UnsentReceipt? {
        guard let record = try record(id) else { return nil }
        if record.isRemoved { return .removal }
        return record.isUnsent ? .value(ReceiptValueDTO(record.receipt)) : nil
    }

    func unsentIDs() throws -> Set<UUID> {
        let records = try open().fetch(FetchDescriptor<ReceiptRecord>(
            predicate: #Predicate { $0.isUnsent || $0.isRemoved }
        ))
        return Set(records.map(\.id))
    }

    /// The server has `sent`. A change that was made meanwhile stays unsent.
    func markSent(_ id: UUID, _ sent: UnsentReceipt) throws {
        guard let record = try record(id) else { return }
        let context = try open()
        switch sent {
        case .removal: context.delete(record)
        case let .value(value): if ReceiptValueDTO(record.receipt) == value { record.isUnsent = false }
        }
        try save(context)
    }
}
