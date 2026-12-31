import Core
import Foundation
import Testing
@testable import Transfers

/// The app was closed while a transfer had no answer. This is the next start.
@MainActor
struct RestoredTransferTests {
    private func harness(age: TimeInterval = 60, _ transfer: TransferReview = review()) -> Harness {
        let sent = SentTransfer(confirmed(transfer), sentAt: moment.addingTimeInterval(-age))
        return Harness(leftBehind: sent)
    }

    @Test func theBankIsAskedAndTheAnswerIsShown() async {
        let harness = harness()
        harness.repository.set { $0.lookups = [.success(receipt("trf_00001", .completed))] }
        await harness.model.settleUnanswered()
        #expect(harness.model.state == .completed(receipt("trf_00001", .completed)))
        #expect(harness.repository.snapshot.lookedUpKeys == [key.value])
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
        #expect(harness.sent.saved == nil)
        #expect(harness.refreshed.times == 1)
    }

    /// The person may have paid some other way since. Only their tap may send it.
    @Test func whatTheBankNeverSawIsNotSentUntilThePersonAsks() async {
        let harness = harness()
        harness.repository.set { $0.lookups = [.success(nil), .success(nil)]; $0.submits = [.success(receipt())] }
        await harness.model.settleUnanswered()
        #expect(harness.model.hasUnanswered)
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
        await harness.model.checkStatus()
        #expect(harness.model.state == .pending(receipt()))
        #expect(harness.repository.snapshot.submittedKeys == [key.value])
    }

    @Test func withoutAConnectionItWaitsQuietly() async {
        let harness = harness()
        harness.repository.set { $0.lookups = [.failure(.unknownOutcome)] }
        await harness.model.settleUnanswered()
        #expect(harness.model.hasUnanswered)
        #expect(harness.model.notice == nil)
        #expect(harness.sent.saved?.key == key)
    }

    @Test func afterTooLongThePersonIsSentToTheirTransactions() async {
        let harness = harness(age: 48 * 3600)
        harness.repository.set { $0.lookups = [.success(nil)] }
        await harness.model.settleUnanswered()
        #expect(harness.model.state == .draft(draft(), notice: .checkTransactions))
        #expect(harness.model.notice == .checkTransactions)
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
    }

    @Test func aTransferThatCannotBeReadIsSaidSo() async {
        let harness = harness()
        harness.sent.set { $0.cannotRead = true }
        await harness.model.settleUnanswered()
        #expect(harness.model.notice == .checkTransactions)
        #expect(!harness.model.hasUnanswered)
    }

    /// The price must be for the transfer that was saved, or a changed file could send another amount.
    @Test func aSavedPriceForAnotherAmountIsNotTaken() async {
        let quote = Quote(
            id: "qt_1", fromAccountID: "acc_main", amount: amount("999.00"), rate: nil,
            fee: amount("0.00"), debit: amount("999.00"), expiresAt: moment
        )
        let harness = Harness(
            leftBehind: SentTransfer(draft: draft(), quote: quote, key: key, approval: approval, sentAt: moment)
        )
        await harness.model.settleUnanswered()
        #expect(!harness.model.hasUnanswered)
        #expect(harness.model.notice == .checkTransactions)
    }

    /// Somebody quick reaches the form first. A new transfer would take the place of the one without an answer.
    @Test func noNewTransferCanBeReviewedMeanwhile() async {
        let harness = harness()
        await harness.reachReview(amountText: "5.00")
        #expect(harness.model.hasUnanswered)
        #expect(harness.repository.snapshot.quoteCalls == 0)
    }

    @Test func theDeviceIsReadOnce() async {
        let harness = harness()
        harness.repository.set { $0.lookups = [.success(receipt("trf_00001", .completed))] }
        await harness.model.settleUnanswered()
        harness.sent.set { $0.saved = SentTransfer(confirmed(), sentAt: moment) }
        harness.model.startOver()
        await harness.model.restore()
        #expect(!harness.model.hasUnanswered)
    }
}
