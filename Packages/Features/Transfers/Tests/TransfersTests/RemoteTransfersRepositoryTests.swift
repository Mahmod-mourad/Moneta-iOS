import Core
import Foundation
import Testing
@testable import Transfers

struct RemoteTransfersRepositoryTests {
    let server = ScriptedServer()
    var repository: RemoteTransfersRepository { RemoteTransfersRepository(client: server.client, door: SessionDoor()) }

    private func body(of request: URLRequest) -> [String: Any] {
        (try? JSONSerialization.jsonObject(with: request.httpBody ?? Data())) as? [String: Any] ?? [:]
    }

    /// The answer is lost, the session ends, and someone else signs in before the lookup.
    @Test func afterTheSessionNothingIsAskedOrSentAgain() async {
        let door = SessionDoor()
        let repository = RemoteTransfersRepository(client: server.client, door: door)
        let sent = FakeSentTransferStore()
        server.queue(.answer(500, "{}"), .answer(200, #"{"items":[]}"#), .answer(201, transferJSON))
        server.onRequest { door.close() }
        #expect(await SubmitTransferUseCase(repository: repository, sent: sent).execute(confirmed()) == .unknown)
        #expect(server.requests.count == 1)
        door.open()
        #expect(await SubmitTransferUseCase(repository: repository, sent: sent).checkStatus(confirmed()) == .notFound)
    }

    // MARK: Quote

    @Test func asksForAQuoteWithATwoDecimalAmount() async throws {
        server.queue(.answer(201, quoteJSON))
        let result = try await repository.quote(for: validated(draft(amount: "100", currency: .usd)))
        #expect(result.id == "qt_1")
        #expect(result.rate == Decimal(string: "0.92"))
        #expect(result.debit == amount("93.00"))
        #expect(result.fee == amount("1.00"))
        let sent = try #require(server.requests.first)
        #expect(sent.url?.path == "/transfer-quotes")
        #expect(body(of: sent)["amount"] as? String == "100.00")
        #expect(body(of: sent)["currency"] as? String == "USD")
    }

    @Test(arguments: [
        ("\"amount\":\"100.00\"", "\"amount\":\"200.00\""),
        ("\"fromAccountId\":\"acc_main\"", "\"fromAccountId\":\"acc_other\"")
    ])
    func aQuoteForAnotherAmountOrAccountIsRefused(original: String, changed: String) async {
        server.queue(.answer(201, quoteJSON.replacingOccurrences(of: original, with: changed)))
        let request = validated(draft(amount: "100", currency: .usd))
        await #expect(throws: TransferError.notSent(.unknown)) { try await repository.quote(for: request) }
    }

    @Test func aQuoteWithAnUnreadableAmountIsRefused() async {
        server.queue(.answer(201, quoteJSON.replacingOccurrences(of: "93.00", with: "93,00")))
        await #expect(throws: TransferError.notSent(.unknown)) { try await repository.quote(for: validated()) }
    }

    // MARK: Submit

    @Test func submitSendsTheKeyInAHeaderAndNeverInTheBody() async throws {
        server.queue(.answer(201, transferJSON))
        let result = try await repository.submit(confirmed())
        #expect(result.id == "trf_00001")
        #expect(result.status == .pending)
        let sent = try #require(server.requests.first)
        #expect(sent.value(forHTTPHeaderField: "Idempotency-Key") == key.value)
        #expect(sent.httpMethod == "POST")
        #expect(sent.url?.path == "/transfers")
        let fields = body(of: sent)
        #expect(fields["quoteId"] as? String == "qt_1")
        #expect(fields["amount"] as? String == "100.00")
        #expect(!fields.keys.contains("idempotencyKey"))
        #expect(fields["approval"] as? [String: String] == ["keyId": "key_1", "signature": approval.signature])
        #expect((fields["recipient"] as? [String: Any])?["iban"] as? String == validIBAN)
    }

    @Test(arguments: [
        (422, "insufficient_funds", TransferError.rejected(.insufficientFunds)),
        (422, "invalid_iban", .rejected(.invalidIBAN)),
        (422, "limit_exceeded", .rejected(.limitExceeded)),
        (422, "same_account", .rejected(.sameAccount)),
        (422, "quote_mismatch", .rejected(.quoteUnusable)),
        (404, "quote_not_found", .rejected(.quoteUnusable)),
        (400, "invalid_request", .rejected(.invalidRequest)),
        (422, "signature_invalid", .rejected(.approvalInvalid)),
        (422, "something_new", .rejected(.other)),
        (409, "balance_changed", .conflict(quoteExpired: false)),
        (409, "quote_expired", .conflict(quoteExpired: true))
    ])
    func theServersCodeDecidesTheOutcome(status: Int, code: String, expected: TransferError) async {
        server.queue(.answer(status, errorBody(code)))
        await #expect(throws: expected) { try await repository.submit(confirmed()) }
    }

    @Test(arguments: [
        ScriptedServer.Step.fail(.timedOut), .fail(.notConnectedToInternet), .fail(.networkConnectionLost),
        .answer(500, ""), .answer(503, ""), .answer(502, errorBody("internal_error")), .answer(200, "not json"),
        .answer(201, #"{"id":"x"}"#), .answer(418, "")
    ])
    func aLostOrUnreadableAnswerIsAnUnknownOutcomeNotAFailure(step: ScriptedServer.Step) async {
        server.queue(step)
        await #expect(throws: TransferError.unknownOutcome) { try await repository.submit(confirmed()) }
    }

    @Test func aCancelledSubmitIsAnUnknownOutcomeBecauseTheRequestMayHaveLeft() {
        #expect(TransferErrorClassifier.classifySubmit(CancellationError()) == .unknownOutcome)
    }

    @Test func aReceiptWithAnUnknownStatusIsAnUnknownOutcome() async {
        server.queue(.answer(201, transferJSON.replacingOccurrences(of: "pending", with: "teleported")))
        await #expect(throws: TransferError.unknownOutcome) { try await repository.submit(confirmed()) }
    }

    @Test(arguments: [(429, "rate_limited", AppError.rateLimited), (403, "forbidden", .unknown)])
    func aRefusalBeforeAnythingHappenedIsNotAnUnknownOutcome(status: Int, code: String, error: AppError) async {
        server.queue(.answer(status, errorBody(code)))
        let thrown = await #expect(throws: TransferError.self) { try await repository.submit(confirmed()) }
        #expect(thrown == .notSent(error))
    }

    // MARK: The key of this phone

    @Test func theKeyIsSentWithThePasswordOnlyWhenThereIsOne() async throws {
        server.queue(.answer(200, #"{"id":"key_1"}"#), .answer(201, #"{"id":"key_1"}"#))
        let publicKey = Data([1, 2, 3])
        #expect(try await repository.registerKey(publicKey, password: nil) == "key_1")
        #expect(try await repository.registerKey(publicKey, password: "secret") == "key_1")
        #expect(server.requests.map { $0.url?.path } == ["/signing-keys", "/signing-keys"])
        #expect(body(of: server.requests[0]) as? [String: String] == ["publicKey": "AQID"])
        #expect(body(of: server.requests[1]) as? [String: String] == ["publicKey": "AQID", "password": "secret"])
    }

    @Test(arguments: [
        (403, String?.none, KeyRegistrationError.passwordRequired), (403, "typo", .wrongPassword),
        (429, "typo", .notRegistered(.rateLimited)), (503, nil, .notRegistered(.serverUnavailable))
    ])
    func whyAKeyWasNotTaken(status: Int, password: String?, expected: KeyRegistrationError) async {
        server.queue(.answer(status, errorBody("any_code")))
        await #expect(throws: expected) { try await repository.registerKey(Data([1]), password: password) }
    }

    // MARK: Status and lookup

    @Test func statusReadsOneTransfer() async throws {
        server.queue(.answer(200, transferJSON.replacingOccurrences(of: "pending", with: "completed")))
        #expect(try await repository.receipt(id: "trf_00001").status == .completed)
        #expect(server.requests.first?.url?.path == "/transfers/trf_00001")
    }

    @Test func lookupByKeyPutsTheKeyInTheQueryAndFindsOneOrNone() async throws {
        server.queue(.answer(200, #"{"items":[]}"#), .answer(200, "{\"items\":[\(transferJSON)]}"))
        #expect(try await repository.receipt(forKey: key) == nil)
        #expect(try await repository.receipt(forKey: key)?.id == "trf_00001")
        #expect(server.requests.first?.url?.query == "idempotencyKey=\(key.value)")
        #expect(server.requests.first?.httpMethod == "GET")
    }

    @Test func aFailedLookupIsReportedNotTreatedAsNothingFound() async {
        server.queue(.fail(.timedOut))
        await #expect(throws: TransferError.notSent(.timeout)) { try await repository.receipt(forKey: key) }
    }

    @Test func theErrorMessageFromTheServerNeverEscapes() async {
        server.queue(.answer(422, errorBody("insufficient_funds")))
        let thrown = await #expect(throws: TransferError.self) { try await repository.submit(confirmed()) }
        #expect(!String(describing: thrown).contains("message the app must never show"))
    }
}
