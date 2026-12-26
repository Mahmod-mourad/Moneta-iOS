import Core
import Foundation
import Testing
@testable import Transfers

/// What happens when the answer is lost, and after the server has the transfer.
@MainActor
struct TransferFlowOutcomeTests {
    let harness = Harness()
    var model: TransferFlowViewModel { harness.model }

    // MARK: The outcome is unknown

    @Test func aLostAnswerLocksTheFormUntilTheStatusIsChecked() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome)]
        }
        await model.confirm(locale: harness.english)
        guard case .outcomeUnknown = model.state else { Issue.record("not unknown"); return }
        #expect(harness.refreshed.times == 0)
        model.backToEdit()
        model.cancel()
        guard case .outcomeUnknown = model.state else { Issue.record("the state moved"); return }
    }

    @Test func checkingFindsTheTransferTheServerHad() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome), .success(receipt())]
        }
        await model.confirm(locale: harness.english)
        await model.checkStatus()
        #expect(model.state == .pending(receipt()))
        #expect(harness.repository.snapshot.submittedKeys.count == 1)
        #expect(harness.refreshed.times == 1)
    }

    @Test func aPendingTransferFoundByCheckingIsFollowedUntilItSettlesAndBalancesRefresh() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome), .success(receipt())]
            $0.statuses = [.success(receipt("trf_00001", .completed))]
        }
        await model.confirm(locale: harness.english)
        let roundBefore = model.trackingRound
        await model.checkStatus()
        #expect(model.trackingRound == roundBefore + 1)
        await model.trackPending()
        #expect(model.state == .completed(receipt("trf_00001", .completed)))
        #expect(harness.refreshed.times == 2)
    }

    @Test func checkingThatFindsNothingSendsTheSameRequestAgainWithTheSameKey() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome), .success(receipt())]
            $0.lookups = [.failure(.unknownOutcome), .success(nil), .success(nil)]
        }
        await model.confirm(locale: harness.english)
        await model.checkStatus()
        #expect(model.state == .pending(receipt()))
        let keys = harness.repository.snapshot.submittedKeys
        #expect(keys.count == 2)
        #expect(Set(keys).count == 1)
    }

    @Test func checkingWhileStillOfflineSaysSoAndChangesNothing() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome), .failure(.notSent(.offline))]
        }
        await model.confirm(locale: harness.english)
        await model.checkStatus()
        #expect(model.notice == .statusUnavailable)
        guard case .outcomeUnknown = model.state else { Issue.record("state moved"); return }
    }

    /// The bank may still be working on the first request, so these answers to the second one say nothing about it.
    @Test(arguments: [TransferError.notSent(.rateLimited), .notSent(.sessionExpired), .conflict(quoteExpired: false)])
    func anAnswerToTheSecondSendThatProvesNothingKeepsTheQuestionOpen(error: TransferError) async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(error)]
            $0.lookups = [.failure(.unknownOutcome), .success(nil), .success(receipt())]
        }
        await model.confirm(locale: harness.english)
        await model.checkStatus()
        guard case .outcomeUnknown = model.state else { Issue.record("it said the transfer was not sent"); return }
        #expect(model.notice == .statusUnavailable)
        #expect(harness.refreshed.times == 0)
        // The first request got through after all, and it is found by the key it was sent with.
        await model.checkStatus()
        #expect(model.state == .pending(receipt()))
        #expect(harness.keys.count == 1)
    }

    /// An expired price is refused for good, so the first request can no longer arrive and the person may go on.
    @Test func anExpiredPriceOnTheSecondSendEndsTheWait() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(.conflict(quoteExpired: true))]
            $0.lookups = [.failure(.unknownOutcome), .success(nil)]
            $0.quotes = [.success(quote("qt_2"))]
        }
        await model.confirm(locale: harness.english)
        await model.checkStatus()
        guard case let .awaitingAuth(fresh) = model.state else { Issue.record("no way out"); return }
        #expect(fresh.quote.id == "qt_2")
        #expect(model.notice == .quoteExpired)
    }

    // MARK: After the server has it

    @Test func followingAPendingTransferUpdatesBalancesWhenItSettles() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.success(receipt())]
            $0.statuses = [.success(receipt("trf_00001", .completed))]
        }
        await model.confirm(locale: harness.english)
        await model.trackPending()
        #expect(model.state == .completed(receipt("trf_00001", .completed)))
        #expect(harness.refreshed.times == 2)
    }

    @Test func leavingTheScreenStopsFollowingAndKeepsItPending() async {
        let slow = Harness(schedule: PollSchedule(delays: Array(repeating: .seconds(1), count: 100)))
        await slow.reachReview()
        slow.repository.set {
            $0.submits = [.success(receipt())]
            $0.statuses = Array(repeating: .success(receipt()), count: 100)
        }
        await slow.model.confirm(locale: slow.english)
        let following = Task { await slow.model.trackPending() }
        for _ in 0 ..< 10 { await Task.yield() }
        following.cancel()
        await following.value
        let seen = slow.repository.snapshot.statusCalls
        for _ in 0 ..< 20 { await Task.yield() }
        #expect(slow.repository.snapshot.statusCalls == seen)
        #expect(slow.model.state == .pending(receipt()))
    }

    /// The bank can take a day to settle a transfer. Until then the button is on the screen, so it has to work.
    @Test func aPendingTransferDoesNotStopThePersonFromMakingAnother() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.success(receipt())] }
        await model.confirm(locale: harness.english)
        #expect(model.state == .pending(receipt()))
        model.startOver()
        guard case .draft = model.state else { Issue.record("the button did nothing"); return }
        #expect(model.draft.amountText.isEmpty)
        #expect(model.draft.fromAccountID == "acc_main")
        #expect(harness.repository.snapshot.submittedKeys.count == 1)
    }

    @Test(arguments: [TransferStatus.pending, .completed, .failed])
    func aLateAnswerAboutTheEarlierTransferLeavesTheNewFormAlone(status: TransferStatus) async {
        let screen = Screen()
        // The new transfer is started while the last check of the earlier one is on its way.
        let slow = Harness(schedule: PollSchedule(delays: [.seconds(1)])) { _ in await screen.model?.startOver() }
        screen.model = slow.model
        await slow.reachReview()
        slow.repository.set {
            $0.submits = [.success(receipt())]
            $0.statuses = [.success(receipt("trf_00001", status))]
        }
        await slow.model.confirm(locale: slow.english)
        await slow.model.trackPending()
        guard case .draft = slow.model.state else { Issue.record("not on the new form"); return }
        #expect(slow.repository.snapshot.statusCalls == 1)
        #expect(slow.model.notice == nil)
    }

    @Test func aNewTransferStartsEmptyFromTheSameAccount() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.success(receipt("trf_00001", .completed))] }
        await model.confirm(locale: harness.english)
        model.startOver()
        guard case .draft = model.state else { Issue.record("not a new form"); return }
        #expect(model.draft.amountText.isEmpty)
        #expect(model.draft.recipientName.isEmpty)
        #expect(model.draft.fromAccountID == "acc_main")
    }
}
