import Foundation
import Synchronization
@testable import Transfers

/// Keeps the transfer in memory, and can fail like a full or broken disk.
final class FakeSentTransferStore: SentTransferStore {
    struct Broken: Error {}

    struct Disk {
        var saved: SentTransfer?
        var cannotSave = false
        var cannotRead = false
        var saves = 0
    }

    private let disk = Mutex(Disk())

    init(_ saved: SentTransfer? = nil) {
        disk.withLock { $0.saved = saved }
    }

    func set(_ change: (inout Disk) -> Void) { disk.withLock { change(&$0) } }
    var saved: SentTransfer? { disk.withLock { $0.saved } }
    var saves: Int { disk.withLock { $0.saves } }

    func save(_ transfer: SentTransfer) throws {
        try disk.withLock { disk in
            if disk.cannotSave { throw Broken() }
            disk.saved = transfer
            disk.saves += 1
        }
    }

    func load() throws -> SentTransfer? {
        try disk.withLock { disk in
            if disk.cannotRead { throw Broken() }
            return disk.saved
        }
    }

    func clear() { disk.withLock { $0.saved = nil } }
}
