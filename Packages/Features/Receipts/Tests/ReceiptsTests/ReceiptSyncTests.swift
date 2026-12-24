import Core
import Foundation
import MonetaNetworking
@testable import Receipts
import Sync
import Synchronization
import Testing

/// The server's side of receipts, like the mock API: the last change wins and a deleted one stays deleted.
final class FakeReceiptServer: HTTPTransport {
    private struct State {
        var entries: [String: [String: any Sendable]] = [:]
        var removed: Set<String> = []
        var bodies: [Data] = []
        var failure: URLError.Code?
        var refusesWith: Int?
        var losesNextAnswer = false
    }

    private let state = Mutex(State())

    var ids: [String] { state.withLock { $0.entries.keys.sorted() } }
    var bodies: [Data] { state.withLock { $0.bodies } }
    func value(_ id: UUID, _ field: String) -> String? {
        state.withLock { $0.entries[id.uuidString.lowercased()]?[field] as? String }
    }

    func fail(_ code: URLError.Code?) { state.withLock { $0.failure = code } }
    func refuse(with status: Int?) { state.withLock { $0.refusesWith = status } }
    func loseNextAnswer() { state.withLock { $0.losesNextAnswer = true } }
    func removeElsewhere(_ id: UUID) {
        state.withLock {
            $0.entries[id.uuidString.lowercased()] = nil
            $0.removed.insert(id.uuidString.lowercased())
        }
    }

    func addElsewhere(_ id: UUID, _ changes: [String: any Sendable] = [:]) {
        let entry: [String: any Sendable] = [
            "id": id.uuidString.lowercased(), "transactionId": NSNull(), "merchant": "Bakery", "total": "4.80",
            "currency": "EUR", "date": "2026-12-20", "addedAt": "2026-12-20T09:00:00Z"
        ]
        state.withLock { $0.entries[id.uuidString.lowercased()] = entry.merging(changes) { $1 } }
    }

    var client: APIClient {
        var configuration = APIClientConfiguration(baseURL: URL(filePath: "/"))
        configuration.retryPolicy.maxAttempts = 1
        return APIClient(configuration: configuration, transport: self)
    }

    func send(_ request: URLRequest) async throws -> HTTPResponse {
        try state.withLock { state in
            if let failure = state.failure { throw URLError(failure) }
            let id = request.url?.lastPathComponent ?? ""
            switch request.httpMethod {
            case "GET": return try Self.json(["items": Array(state.entries.values)])
            case "DELETE":
                state.entries[id] = nil
                state.removed.insert(id)
                return HTTPResponse(status: 204)
            default:
                if let status = state.refusesWith { return HTTPResponse(status: status) }
                if state.removed.contains(id) { return HTTPResponse(status: 410) }
                let body = request.httpBody ?? Data()
                state.bodies.append(body)
                var entry: [String: any Sendable] = ["id": id]
                for (key, value) in try JSONSerialization.jsonObject(with: body) as? [String: Any] ?? [:] {
                    entry[key] = value as? String ?? NSNull()
                }
                state.entries[id] = entry
                if state.losesNextAnswer {
                    state.losesNextAnswer = false
                    throw URLError(.networkConnectionLost)
                }
                return try Self.json(entry)
            }
        }
    }

    private static func json(_ object: [String: Any]) throws -> HTTPResponse {
        HTTPResponse(status: 200, data: try JSONSerialization.data(withJSONObject: object))
    }
}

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
        let day = try #require(Calendar.receipts.date(from: DateComponents(year: 2026, month: 12, day: 22)))
        return Receipt(
            id: UUID(), transactionID: nil, details: ReceiptDetails(merchant: "Café", total: money, date: day),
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
        try await phone().receipts.delete(kept.id)
        #expect(try await phone().receipts.all().isEmpty)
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

    @Test(arguments: [400, 403, 404]) func aReceiptTheServerDoesNotTakeStaysOnThePhone(status: Int) async throws {
        let one = try phone()
        server.refuse(with: status)
        let kept = try receipt()
        try await one.receipts.add(kept, jpeg: try picture())
        await one.sync.sync()
        await one.sync.sync()
        #expect(try await one.receipts.all().map(\.id) == [kept.id])
        #expect(await !one.sync.hasUnsentEdits())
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

    @Test func aNameFitsWhatTheServerAllows() throws {
        let long = String(repeating: "👨‍👩‍👧‍👦", count: 80)
        let details = try SaveReceiptUseCase.details(merchant: "Café\nNord", totalText: "", currency: .eur, date: nil)
        #expect(details.merchant == "Café Nord")
        let cut = try SaveReceiptUseCase.details(merchant: long, totalText: "", currency: .eur, date: nil).merchant
        #expect(cut.utf16.count <= 80 && !cut.isEmpty && long.hasPrefix(cut))
    }
}
