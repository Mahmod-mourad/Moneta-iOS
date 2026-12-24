import Testing
@testable import Transfers

@MainActor
struct TransferResultTests {
    @Test func onlyAnEndingIsAResult() {
        let form = TransferState.draft(TransferDraft(fromAccountID: "", currency: .eur), notice: nil)
        #expect(TransferResult(entering: .completed(receipt("trf_1", .completed)), from: form) == .completed)
        #expect(TransferResult(entering: .failed(.declined(receipt())), from: form) == .declined)
        #expect(TransferResult(entering: .pending(receipt()), from: form) == nil)
        #expect(TransferResult(entering: .cancelled, from: form) == nil)
        #expect(TransferResult(entering: form, from: form) == nil)
    }

    @Test func aRefusalIsNotADecline() async {
        let harness = Harness()
        await harness.reachReview()
        harness.repository.set { $0.submits = [.failure(.rejected(.insufficientFunds))] }
        await harness.model.confirm(locale: harness.english)
        #expect(harness.log.results == [.refused])
    }

    /// The person sees "we do not know yet" first and the end later, and both are reported.
    @Test func aLostAnswerIsReportedAndThenTheEnd() async {
        let harness = Harness()
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome), .success(receipt("trf_00001", .completed))]
        }
        await harness.model.confirm(locale: harness.english)
        await harness.model.checkStatus()
        #expect(harness.log.results == [.unknown, .completed])
    }

    /// Staying in a state, for example after a second failed status check, is not a second result.
    @Test func theSameStateIsNotCountedTwice() {
        let done = TransferState.completed(receipt("trf_1", .completed))
        #expect(TransferResult(entering: done, from: done) == nil)
    }
}
