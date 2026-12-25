import Core
import Foundation
import MonetaNetworking
@testable import Receipts
import Sync
import Testing

/// Phones against the fake server, through the real store, queue and engine.
struct ReceiptSyncTests {
    private let server = FakeReceiptServer()
    private let folder = URL.temporaryDirectory.appending(path: "receipt-sync-\(UUID().uuidString)")

    private struct Phone {
        let sync: SyncEngine
        let receipts: SyncedReceiptsRepository
    }

    /// Started again with the same name, it is the app after a relaunch.
    private func phone(_ name: String = "one") throws -> Phone {
        let folder = folder.appending(path: name)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = SyncEngine(url: folder.appending(path: "queue.store"))
        let local = LocalReceiptsRepository(folder: folder)
        sync.register(ReceiptParticipant(client: server.client, local: local))
        return Phone(sync: sync, receipts: SyncedReceiptsRepository(local: local, sync: sync))
    }

    private func receipt(_ total: String? = "10.66", _ currency: Currency = .usd) throws -> Receipt {
        let money = try total.map { try #require(Money(decimalString: $0, currency: currency)) }
        return Receipt(
            id: UUID(), transactionID: nil,
            details: ReceiptDetails(merchant: "Café", total: money, day: ReceiptDay("2026-12-22")),
            addedAt: Date(timeIntervalSince1970: 1_797_000_000.25)
        )
    }

    private func picture() throws -> Data { try Pictures.jpeg(width: 80, height: 40) }

    @Test func onlyWhatItSaysIsSentAndNeverThePicture() async throws {
        let one = try phone()
        let kept = try receipt("12345.6", .egp)
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        #expect(server.value(kept.id, "total") == "12345.60")
        #expect(server.value(kept.id, "date") == "2026-12-22")
        let body = try #require(server.bodies.first)
        let object = try #require(try JSONSerialization.jsonObject(with: body) as? [String: Any])
        #expect(Set(object.keys) == ["transactionId", "merchant", "total", "currency", "date", "addedAt"])
        #expect(body.count < 250, "There is no room for a picture in it")
    }

    @Test func anotherPhoneSeesItWithoutThePicture() async throws {
        let (one, two) = (try phone("one"), try phone("two"))
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        try await one.receipts.link(kept.id, to: "t1")
        await one.sync.sync()
        await two.sync.sync()
        let seen = try #require(try await two.receipts.all().first)
        #expect(seen.details == kept.details)
        #expect(seen.transactionID == "t1")
        #expect(!seen.hasPicture)
        #expect(try await one.receipts.all().first?.hasPicture == true)
    }

    @Test func whatIsKeptOfflineIsSentAfterARelaunch() async throws {
        server.fail(.notConnectedToInternet)
        let kept = try receipt(nil)
        try await phone().receipts.add(kept, jpeg: try picture())
        #expect(server.ids.isEmpty)
        server.fail(nil)
        await try phone().sync.sync()
        #expect(server.ids == [kept.id.uuidString.lowercased()])
        #expect(server.value(kept.id, "total") == nil)
    }

    /// The server's list was read while the deletion still waited.
    @Test func aDeletedReceiptDoesNotComeBack() async throws {
        let kept = try receipt()
        try await phone().receipts.add(kept, jpeg: try picture())
        await try phone().sync.sync()
        server.fail(.notConnectedToInternet)
        let deleting = try phone()
        try await deleting.receipts.delete(kept.id)
        #expect(try await phone().receipts.all().isEmpty)
        // The app was stopped. Two apps on one store never happen, and this failed once, most likely because of that.
        await deleting.sync.sync()
        deleting.sync.close()
        server.fail(nil)
        let again = try phone()
        try await ReceiptParticipant(client: server.client, local: again.receipts.local).pull()
        #expect(try await again.receipts.all().isEmpty)
        await again.sync.sync()
        #expect(server.ids.isEmpty)
        await again.sync.sync()
        #expect(try await again.receipts.all().isEmpty)
    }

    /// The picture is the only copy, whatever the server says.
    @Test func theServerNeverRemovesAReceiptWithAPicture() async throws {
        let (one, two) = (try phone("one"), try phone("two"))
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        await two.sync.sync()
        server.removeElsewhere(kept.id)
        await two.sync.sync()
        #expect(try await two.receipts.all().isEmpty)
        await one.sync.sync()
        #expect(try await one.receipts.all().map(\.id) == [kept.id])
        #expect(try await one.receipts.image(kept.id, pixels: 20).width == 20)
        try await one.receipts.link(kept.id, to: "t1")
        await one.sync.sync()
        #expect(server.ids.isEmpty)
        #expect(await !one.sync.hasUnsentEdits(), "Nothing waits for ever for a receipt that is gone")
    }

    /// The server still has the older transaction while the new choice waits.
    @Test func anUnsentChangeIsNotOverwritten() async throws {
        let one = try phone()
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        server.fail(.notConnectedToInternet)
        try await one.receipts.link(kept.id, to: "t2")
        server.fail(nil)
        try await ReceiptParticipant(client: server.client, local: one.receipts.local).pull()
        #expect(try await one.receipts.all().first?.transactionID == "t2")
        await one.sync.sync()
        #expect(server.value(kept.id, "transactionId") == "t2")
        server.addElsewhere(kept.id, ["transactionId": "t3", "total": "9.00"])
        await one.sync.sync()
        let changed = try #require(try await one.receipts.all().first)
        #expect(changed.transactionID == "t3")
        #expect(changed.details.total?.minorUnits == 900)
        #expect(changed.hasPicture)
    }

    @Test func aLostAnswerIsSentAgainWithoutHarm() async throws {
        let one = try phone()
        server.loseNextAnswer()
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        await one.sync.sync()
        #expect(server.ids.count == 1)
        #expect(await !one.sync.hasUnsentEdits())
    }

    /// A pull after it must not undo what the person did, and a later change is sent again.
    @Test(arguments: [400, 403, 404]) func whatTheServerDoesNotTakeStaysOnThePhone(status: Int) async throws {
        let one = try phone()
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        server.refuse(with: status)
        try await one.receipts.link(kept.id, to: "t1")
        await one.sync.sync()
        await one.sync.sync()
        #expect(try await one.receipts.all().map(\.transactionID) == ["t1"])
        #expect(server.value(kept.id, "transactionId") == nil)
        #expect(await !one.sync.hasUnsentEdits(), "It is not sent for ever")
        server.refuse(with: nil)
        try await one.receipts.link(kept.id, to: "t2")
        await one.sync.sync()
        #expect(server.value(kept.id, "transactionId") == "t2")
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
    }

    /// The queue cannot be written, or the app is stopped before it is. The next start sends it.
    @Test func aChangeThatMissedTheQueueIsSentAtTheNextStart() async throws {
        let one = try phone()
        let (deleted, added) = (try receipt(), try receipt())
        try await one.receipts.add(deleted, jpeg: try picture())
        await one.sync.sync()
        one.sync.close()
        try await one.receipts.delete(deleted.id)
        try await one.receipts.add(added, jpeg: try picture())
        #expect(try await one.sync.operations(in: ReceiptParticipant.name).isEmpty)
        let again = try phone()
        await again.receipts.sendWhatWasMissed()
        await again.sync.sync()
        #expect(server.ids == [added.id.uuidString.lowercased()])
        await again.receipts.sendWhatWasMissed()
        #expect(try await again.sync.operations(in: ReceiptParticipant.name).isEmpty, "Once is enough")
    }

    /// A value this app does not know: showing the rest would look like the whole receipt.
    @Test func whatCannotBeReadIsLeftOut() async throws {
        let one = try phone()
        server.addElsewhere(UUID(), ["currency": "GBP"])
        server.addElsewhere(UUID(), ["total": "-4.80"])
        server.addElsewhere(UUID(), ["date": "soon"])
        let good = UUID()
        server.addElsewhere(good)
        await one.sync.sync()
        #expect(try await one.receipts.all().map(\.id) == [good])
    }

    /// It would read backwards, also next to other text.
    @Test func marksThatTurnTextAroundAreTakenOut() async throws {
        let typed = "Ca\u{202E}fé \u{2066}Nord\u{2069}"
        #expect(try SaveReceiptUseCase.details(
            merchant: typed, totalText: "", currency: .eur, day: nil
        ).merchant == "Café Nord")
        let one = try phone()
        server.addElsewhere(UUID(), ["merchant": typed])
        await one.sync.sync()
        #expect(try await one.receipts.all().first?.details.merchant == "Café Nord")
    }
}
