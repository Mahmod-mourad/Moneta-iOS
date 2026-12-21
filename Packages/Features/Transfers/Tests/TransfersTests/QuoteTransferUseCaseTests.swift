import Testing
@testable import Transfers

struct QuoteTransferUseCaseTests {
    let repository = FakeTransfersRepository()
    var useCase: QuoteTransferUseCase {
        QuoteTransferUseCase(validate: ValidateTransferUseCase(), repository: repository)
    }

    @Test func aBadDraftNeverReachesTheServer() async {
        let outcome = await useCase.execute(draft(amount: "", iban: "nope"))
        guard case let .invalid(issues) = outcome else { Issue.record("expected invalid"); return }
        #expect(Set(issues.keys) == [.amount, .iban])
        #expect(repository.snapshot.quoteCalls == 0)
    }

    @Test func aGoodDraftComesBackAsAReviewOfExactlyWhatWasTyped() async {
        repository.set { $0.quotes = [.success(quote())] }
        let typed = draft(amount: "100.00", name: "  Alex Example ")
        #expect(await useCase.execute(typed) == .review(TransferReview(
            draft: typed,
            transfer: validated(typed),
            quote: quote()
        )))
    }

    @Test func aServerFailureIsReported() async {
        repository.set { $0.quotes = [.failure(.notSent(.offline))] }
        #expect(await useCase.execute(draft()) == .failed(.notSent(.offline)))
    }

    @Test func requotingKeepsTheSameTransferAndTakesTheNewPrice() async {
        let old = review()
        repository.set { $0.quotes = [.success(quote("qt_2", debit: "101.00"))] }
        let fresh = await useCase.requote(old)
        #expect(fresh?.transfer == old.transfer)
        #expect(fresh?.quote.id == "qt_2")
    }

    @Test func requotingGivesNothingWhenTheServerCannotBeReached() async {
        repository.set { $0.quotes = [.failure(.unknownOutcome)] }
        #expect(await useCase.requote(review()) == nil)
    }
}
