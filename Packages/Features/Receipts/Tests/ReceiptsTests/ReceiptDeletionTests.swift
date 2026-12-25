import Foundation
@testable import Receipts
import Sync
import Testing

/// What was deleted here stays deleted, whatever the server still says.
extension ReceiptSyncTests {
    /// The app is stopped while the deletion waits, and the server's list still has the receipt.
    @Test func aDeletedReceiptDoesNotComeBack() async throws {
        let kept = try receipt()
        let first = try phone()
        try await first.receipts.add(kept, jpeg: try picture())
        await first.stop()
        server.fail(.notConnectedToInternet)
        let deleting = try phone()
        try await deleting.receipts.delete(kept.id)
        await deleting.stop()
        server.fail(nil)
        #expect(server.ids.count == 1)
        let again = try phone()
        try await ReceiptParticipant(client: server.client, local: again.receipts.local).pull()
        #expect(try await again.receipts.all().isEmpty)
        await again.sync.sync()
        #expect(server.ids.isEmpty)
        await again.sync.sync()
        #expect(try await again.receipts.all().isEmpty)
    }

    /// The list was read before the deletion, and arrives after it.
    @Test func anOldListDoesNotBringADeletedReceiptBack() async throws {
        let one = try phone()
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        let answer = server.holdNextList()
        async let run: Void = one.sync.sync()
        await answer.untilItIsOnItsWay()
        try await one.receipts.delete(kept.id)
        answer.release()
        await run
        #expect(try await one.receipts.all().isEmpty)
        #expect(server.ids.isEmpty)
    }

    @Test func aRefusedDeletionDoesNotBringItBack() async throws {
        let one = try phone()
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        server.refuseDeletions(with: 403)
        try await one.receipts.delete(kept.id)
        await one.sync.sync()
        await one.sync.sync()
        #expect(server.ids.count == 1)
        #expect(try await one.receipts.all().isEmpty)
        // Only the row that keeps it hidden is left, without what the receipt said.
        let row = try #require(try await one.receipts.local.unsentTexts(kept.id))
        #expect(row == [])
        // Nobody can change a deleted receipt, so the next start has to try again.
        server.refuseDeletions(with: nil)
        one.sync.close()
        let again = try phone()
        await again.receipts.sendWhatWasMissed()
        await again.sync.sync()
        #expect(server.ids.isEmpty)
    }
}

private extension LocalReceiptsRepository {
    /// What a row still says. Nil without a row.
    func unsentTexts(_ id: UUID) throws -> [String]? {
        try record(id).map { row in
            [row.merchant, row.day, row.transactionID, row.currency].compactMap { $0 }.filter { !$0.isEmpty }
        }
    }
}
