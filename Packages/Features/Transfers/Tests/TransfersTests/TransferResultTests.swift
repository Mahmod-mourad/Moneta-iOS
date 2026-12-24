import Testing
@testable import Transfers

struct TransferResultTests {
    @Test func onlyAnEndingIsAResult() {
        let form = TransferState.draft(TransferDraft(fromAccountID: "", currency: .eur), notice: nil)
        #expect(TransferResult(entering: .completed(receipt("trf_1", .completed)), from: form) == .completed)
        #expect(TransferResult(entering: .failed(.declined(receipt())), from: form) == .declined)
        #expect(TransferResult(entering: .pending(receipt()), from: form) == nil)
        #expect(TransferResult(entering: .cancelled, from: form) == nil)
        #expect(TransferResult(entering: form, from: form) == nil)
    }

    /// Staying in a state, for example after a second failed status check, is not a second result.
    @Test func theSameStateIsNotCountedTwice() {
        let done = TransferState.completed(receipt("trf_1", .completed))
        #expect(TransferResult(entering: done, from: done) == nil)
    }
}
