import Core
import CoreGraphics
import Foundation
@testable import Receipts
import Testing

@MainActor
struct ViewModelTests {
    private let now: Date
    private let repository = LocalReceiptsRepository(folder: .newFolder())
    private let cafe: ReceiptTransaction

    init() throws {
        now = try #require(ReceiptFixture.date("2026-12-24"))
        cafe = ReceiptTransaction(
            id: "t1", merchant: "Blue Bottle", bookedAt: try #require(ReceiptFixture.date("2026-12-22")),
            amount: Money(amount: Decimal(string: "-10.66") ?? 0, currency: .usd), category: "Dining"
        )
    }

    private struct Recognizer: TextRecognizing {
        var blocks: [TextBlock] = []
        func blocks(in jpeg: Data) async throws -> [TextBlock] { blocks }
    }

    private struct SameImage: ImagePreparing {
        func prepare(_ data: Data) async throws -> Data {
            if data.isEmpty { throw ReceiptProblem.unreadableImage }
            return data
        }
    }

    private func review(
        _ name: String = "Cafe, dollars", for transaction: ReceiptTransaction? = nil,
        repository: (any ReceiptsRepository)? = nil, fails: Bool = false
    ) throws -> ReviewViewModel {
        let now = now
        let cafe = cafe
        let fixture = try #require(ReceiptFixture.all.first { $0.name == name })
        let reading = ReceiptParser(calendar: ReceiptFixture.calendar).read(fixture.blocks, now: now)
        return ReviewViewModel(
            draft: ReceiptDraft(jpeg: try Pictures.jpeg(width: 80, height: 40), reading: reading),
            for: transaction, locale: Locale(identifier: "en"),
            find: FindMatchesUseCase(transactions: { _ in
                if fails { throw AppError.offline }
                return [cafe]
            }, calendar: ReceiptFixture.calendar, now: { now }),
            save: SaveReceiptUseCase(repository: repository ?? self.repository, now: { now })
        )
    }

    @Test func aMatchIsOfferedAndNotChosen() async throws {
        let model = try review()
        #expect(model.totalText == "10.66")
        #expect(model.currency == .usd)
        #expect(model.marks.map(\.field) == ["receipts.shop", "receipts.total", "receipts.date"])
        await model.findMatches()
        #expect(model.matches.map(\.id) == ["t1"])
        #expect(model.chosen == nil)
        #expect(await model.save())
        #expect(try await repository.all().map(\.transactionID) == [nil])
    }

    @Test func aChoiceGoesWhenItDoesNotFitAnyMore() async throws {
        let model = try review()
        await model.findMatches()
        model.chosen = cafe
        model.totalText = "99"
        await model.findMatches()
        #expect(model.chosen == nil)
        #expect(model.shownTotal == nil, "The person's own number has no guess to be sure of")
    }

    /// The person accepted another category for it on this screen.
    @Test func aChoiceStaysWhenItsCategoryChanges() async throws {
        let model = try review()
        model.chosen = ReceiptTransaction(
            id: cafe.id, merchant: cafe.merchant, bookedAt: cafe.bookedAt, amount: cafe.amount, category: "Other"
        )
        model.merchant = "Blue Bottle"
        await model.findMatches()
        #expect(model.chosen == cafe)
    }

    @Test func aCurrencyThatWasNotReadIsNotASilentGuess() throws {
        let model = try review("Grand total after service")
        #expect(model.currency == .eur && model.currencyCertainty == .low)
        model.currency = .usd
        #expect(model.currencyCertainty == nil, "The person chose it")
        #expect(try review().currencyCertainty == .high)
    }

    @Test func fromATransactionItIsLinkedAndADifferenceIsSaid() async throws {
        let model = try review(for: cafe)
        #expect(!model.hasOtherAmount)
        model.totalText = "9,00"
        #expect(model.hasOtherAmount)
        #expect(await model.save())
        let kept = try #require(try await repository.all().first)
        #expect(kept.transactionID == "t1")
        #expect(kept.details.total == Money(amount: 9, currency: .usd))
    }

    @Test(arguments: [
        "abc", "0", "-5", "1.234", "1.2.3", "1000000000000", "99999999999999999999"
    ]) func aWrongTotalIsNotSaved(text: String) async throws {
        let model = try review()
        model.totalText = text
        #expect(await model.save() == false)
        #expect(model.totalIsWrong)
        #expect(try await repository.all().isEmpty)
        model.totalText = ""
        #expect(!model.totalIsWrong)
        #expect(await model.save(), "A receipt without a total can be kept")
    }

    @Test func offlineTheReceiptCanStillBeKept() async throws {
        let model = try review(fails: true)
        await model.findMatches()
        #expect(model.matchesAreUnknown)
        #expect(await model.save())
    }

    /// A search that fails says nothing about the transaction that the person chose.
    @Test func aChoiceStaysWhenLookingAgainFails() async throws {
        let model = try review(fails: true)
        model.chosen = cafe
        model.merchant = "Blue Bottle"
        await model.findMatches()
        #expect(model.chosen == cafe)
    }

    @Test func nothingIsCalledMissingBeforeItWasLookedFor() async throws {
        let model = try review()
        #expect(!model.hasNoMatch)
        model.totalText = "99"
        await model.findMatches()
        #expect(model.hasNoMatch)
    }

    @Test func aFullPhoneIsSaidAndNothingIsLost() async throws {
        let model = try review(repository: FailingRepository())
        #expect(await model.save() == false)
        #expect(model.hasFailed)
        #expect(model.failedAttempts == 1)
        #expect(model.merchant == "BLUE BOTTLE COFFEE")
    }

    // MARK: Adding

    private func adding(_ recognizer: Recognizer = Recognizer()) -> AddReceiptViewModel {
        let now = now
        return AddReceiptViewModel(read: ReadReceiptUseCase(
            images: SameImage(), recognizer: recognizer, parser: ReceiptParser(calendar: ReceiptFixture.calendar),
            now: { now }
        )) { [self] draft in
            ReviewViewModel(
                draft: draft, for: nil, locale: Locale(identifier: "en"),
                find: FindMatchesUseCase(
                    transactions: { _ in [] }, calendar: ReceiptFixture.calendar, now: { now }
                ),
                save: SaveReceiptUseCase(repository: repository, now: { now })
            )
        }
    }

    @Test func aPictureThatCannotBeOpenedSaysSoAndAnotherCanBeChosen() async {
        let model = adding()
        model.start { Data() }
        await model.finish()
        #expect(model.problem == .image)
        #expect(model.failures == 1)
        model.start { Data([1]) }
        await model.finish()
        #expect(model.problem == nil)
        guard case let .review(review) = model.phase else { return #expect(Bool(false), "No review") }
        #expect(review.draft.reading.isEmpty, "Without text everything is written by hand")
    }

    @Test func aCancelledPictureNeverShowsUp() async {
        let model = adding()
        let gate = Gate()
        model.start { await gate.wait(); return Data([1]) }
        model.cancel()
        await gate.open()
        await Task.yield()
        await model.finish()
        guard case .choosing = model.phase else { return #expect(Bool(false), "It came back") }
        #expect(model.problem == nil)
    }

    // MARK: The list

    @Test func linkingAndDeletingShowEverywhere() async throws {
        let now = now
        let list = ReceiptsViewModel(repository: repository, find: FindMatchesUseCase(
            transactions: { _ in [] }, calendar: ReceiptFixture.calendar, now: { now }
        ))
        _ = await (try review()).save()
        await list.load()
        let id = try #require(list.waiting.first?.id)
        #expect(await list.link(id, to: "t1"))
        #expect(list.waiting.isEmpty)
        #expect(list.receipts(of: "t1").count == 1)
        #expect(await list.delete(id))
        #expect(await list.delete(id), "It is gone, which is what was wanted")
        #expect(list.receipts?.isEmpty == true)
        #expect(!list.showsChangeProblem)
    }
}

private actor Gate {
    private var isOpen = false
    func open() { isOpen = true }
    func wait() async { while !isOpen { await Task.yield() } }
}

private struct FailingRepository: ReceiptsRepository {
    func all() async throws -> [Receipt] { [] }
    func add(_ receipt: Receipt, jpeg: Data) async throws { throw CocoaError(.fileWriteOutOfSpace) }
    func link(_ id: UUID, to transactionID: String?) async throws {}
    func delete(_ id: UUID) async throws {}
    func image(_ id: UUID, pixels: Int) async throws -> CGImage { throw ReceiptProblem.unreadableImage }
    func erase() async {}
}
