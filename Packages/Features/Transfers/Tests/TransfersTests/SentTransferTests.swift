import Core
import Foundation
import Testing
@testable import Transfers

/// The transfer is on the device before the first request, and gone with the answer.
struct SentTransferTests {
    private let repository = FakeTransfersRepository()
    private let sent = FakeSentTransferStore()

    private func useCase(at now: Date = moment) -> SubmitTransferUseCase {
        SubmitTransferUseCase(repository: repository, sent: sent, now: { now })
    }

    @Test func itIsSavedBeforeItIsSent() async {
        let saved = Watcher(sent, answer: receipt())
        let useCase = SubmitTransferUseCase(repository: saved, sent: sent, now: { moment })
        _ = await useCase.execute(confirmed())
        #expect(saved.savedAtSubmit == SentTransfer(confirmed(), sentAt: moment))
    }

    @Test func whatCannotBeSavedIsNotSent() async {
        sent.set { $0.cannotSave = true }
        #expect(await useCase().execute(confirmed()) == .notSent(.unknown))
        #expect(repository.snapshot.submittedKeys.isEmpty)
    }

    @Test(arguments: [
        Result<TransferReceipt, TransferError>.success(receipt()), .failure(.rejected(.insufficientFunds)),
        .failure(.conflict(quoteExpired: false)), .failure(.notSent(.offline))
    ])
    func anAnswerRemovesIt(answer: Result<TransferReceipt, TransferError>) async {
        repository.set { $0.submits = [answer] }
        _ = await useCase().execute(confirmed())
        #expect(sent.saves == 1)
        #expect(sent.saved == nil)
    }

    @Test func aLostAnswerKeepsItAndAnAnswerToTheCheckRemovesIt() async {
        repository.set { $0.lookups = [.failure(.unknownOutcome), .success(receipt())] }
        #expect(await useCase().execute(confirmed()) == .unknown)
        #expect(sent.saved?.key == key)
        #expect(await useCase().checkStatus(confirmed()) == .found(receipt()))
        #expect(sent.saved == nil)
    }

    @Test func aSecondSendThatProvesNothingKeepsIt() async {
        _ = await useCase().execute(confirmed())
        repository.set { $0.submits = [.failure(.notSent(.rateLimited))] }
        #expect(await useCase().resend(confirmed()) == .unknown)
        #expect(sent.saved?.key == key)
    }

    // MARK: How long "never seen" can be trusted

    @Test(arguments: [
        (TimeInterval(0), StatusCheck.notFound), (23 * 3600, .notFound), (23 * 3600 + 1, .forgotten),
        // The clock was set back.
        (-1, .forgotten)
    ])
    func neverSeenProvesNothingAfterTooLong(age: TimeInterval, expected: StatusCheck) async {
        sent.set { $0.saved = SentTransfer(confirmed(), sentAt: moment) }
        repository.set { $0.lookups = [.success(nil)] }
        #expect(await useCase(at: moment.addingTimeInterval(age)).checkStatus(confirmed()) == expected)
        #expect((sent.saved == nil) == (expected == .forgotten))
        #expect(repository.snapshot.submittedKeys.isEmpty)
    }

    /// A transfer that the bank does have is found at any age.
    @Test func anOldTransferThatIsFoundIsAdopted() async {
        sent.set { $0.saved = SentTransfer(confirmed(), sentAt: moment) }
        repository.set { $0.lookups = [.success(receipt())] }
        #expect(await useCase(at: moment.addingTimeInterval(90 * 3600)).checkStatus(confirmed()) == .found(receipt()))
    }
}

/// Looks at the device at the moment of the request.
private final class Watcher: TransfersRepository {
    private let store: FakeSentTransferStore
    private let inner = FakeTransfersRepository()
    private let seen = FakeSentTransferStore()
    private let answer: TransferReceipt

    init(_ store: FakeSentTransferStore, answer: TransferReceipt) {
        self.store = store
        self.answer = answer
    }

    var savedAtSubmit: SentTransfer? { seen.saved }

    func quote(for transfer: ValidatedTransfer) async throws(TransferError) -> Quote {
        try await inner.quote(for: transfer)
    }

    func submit(_: ConfirmedTransfer) async throws(TransferError) -> TransferReceipt {
        seen.set { [store] in $0.saved = store.saved }
        return answer
    }

    func registerKey(_ publicKey: Data, password: String?) async throws(KeyRegistrationError) -> String {
        try await inner.registerKey(publicKey, password: password)
    }

    func receipt(id: String) async throws(TransferError) -> TransferReceipt { try await inner.receipt(id: id) }

    func receipt(forKey key: IdempotencyKey) async throws(TransferError) -> TransferReceipt? {
        try await inner.receipt(forKey: key)
    }
}

/// The file itself.
struct FileSentTransferStoreTests {
    private let folder = URL.temporaryDirectory.appending(path: "sent-\(UUID().uuidString)")
    private var file: URL { folder.appending(path: "transfer-in-flight.json") }

    private func store() throws -> FileSentTransferStore {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return FileSentTransferStore(folder: folder)
    }

    @Test func everythingComesBackExactlyAsItWas() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let typed = draft(amount: "١٢٣٤٫٥٦", name: "ليلى حسن", reference: "Rent \u{1F3E0} \"May\"")
        let price = Quote(
            id: "qt_9", fromAccountID: "acc_main", amount: amount("1234.56"),
            rate: Decimal(string: "1.0837465019", locale: Locale(identifier: "en_US_POSIX")),
            fee: amount("0.10", .usd), debit: amount("1338.05", .usd), expiresAt: moment
        )
        let sent = SentTransfer(draft: typed, quote: price, key: key, approval: approval, sentAt: moment)
        try store().save(sent)
        #expect(try store().load() == sent)
        #expect(throws: Never.self) { try TransferState.draft(draft(), notice: nil).applying(.restored(sent)) }
    }

    @Test func removedMeansGone() throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try store()
        #expect(try store.load() == nil)
        try store.save(SentTransfer(confirmed(), sentAt: moment))
        store.clear()
        #expect(try store.load() == nil)
        #expect(!FileManager.default.fileExists(atPath: file.path))
    }

    @Test(arguments: [("\"version\":2", "\"version\":1"), ("100.00", "1e2x"), ("EUR", "XXX"), ("{", "[")])
    func aFileThatMakesNoSenseIsNotTakenForNone(part: String, damage: String) throws {
        defer { try? FileManager.default.removeItem(at: folder) }
        let store = try store()
        try store.save(SentTransfer(confirmed(), sentAt: moment))
        let text = try String(contentsOf: file, encoding: .utf8)
        try #require(text.contains(part))
        try Data(text.replacingOccurrences(of: part, with: damage).utf8).write(to: file)
        #expect(throws: (any Error).self) { try store.load() }
    }

    @Test func withoutAFolderNothingIsSaved() {
        #expect(throws: (any Error).self) {
            try FileSentTransferStore(folder: nil).save(SentTransfer(confirmed(), sentAt: moment))
        }
    }
}
