import Core
import Foundation
import Testing
@testable import Transfers

@MainActor
struct TransferFlowViewModelTests {
    let harness = Harness()
    var model: TransferFlowViewModel { harness.model }

    // MARK: The form

    @Test func loadsAccountsAndPicksTheFirst() async {
        await model.loadAccounts()
        #expect(model.accounts.count == 2)
        #expect(model.draft.fromAccountID == "acc_main")
        #expect(model.draft.currency == .eur)
        model.select(travelAccount)
        #expect(model.draft.currency == .usd)
    }

    @Test func accountsThatCannotBeLoadedAreReported() async {
        let failing = TransferFlowViewModel(
            quote: model.quote, submit: model.submit, approve: model.approve, poll: model.poll,
            accounts: { throw AppError.offline }, onBalancesChanged: {}
        )
        await failing.loadAccounts()
        #expect(failing.accountsLoad == .failed)
        #expect(failing.notice == .accountsFailed(.offline))
    }

    @Test func aBadFormShowsIssuesAndAsksTheServerNothing() async {
        await model.loadAccounts()
        await model.review()
        #expect(Set(model.issues.keys) == [.amount, .recipientName, .iban])
        #expect(harness.repository.snapshot.quoteCalls == 0)
        guard case .draft = model.state else { Issue.record("left the form"); return }
    }

    @Test func aGoodFormMovesToTheReview() async {
        await harness.reachReview()
        guard case let .awaitingAuth(review) = model.state else { Issue.record("not in review"); return }
        #expect(review.draft.amountText == "100.00")
        #expect(review.quote.id == "qt_1")
        #expect(model.issues.isEmpty)
    }

    @Test func aPriceThatCannotBeFetchedStaysOnTheForm() async {
        await model.loadAccounts()
        model.draft = draft()
        harness.repository.set { $0.quotes = [.failure(.notSent(.offline))] }
        await model.review()
        #expect(model.notice == .quoteFailed(.offline))
        guard case .draft = model.state else { Issue.record("left the form"); return }
    }

    // MARK: Confirming

    @Test func confirmingSendsTheReviewWithOneKeyAndRefreshesBalances() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.success(receipt())] }
        await model.confirm(locale: harness.english)
        #expect(model.state == .pending(receipt()))
        #expect(harness.repository.snapshot.submittedKeys == ["key-1-aaaaaaaaaaaaaaaaaaaa"])
        #expect(harness.keys.count == 1)
        #expect(harness.refreshed.times == 1)
    }

    @Test func theDevicePromptNamesTheExactAmountAndRecipient() async {
        await harness.reachReview()
        harness.signer.script(.cancelled)
        await model.confirm(locale: harness.english)
        let reason = harness.signer.reasons.first ?? ""
        #expect(reason.contains("€100.00"))
        #expect(reason.contains("Alex Example"))
        #expect(reason.contains("3000"))
        #expect(!reason.contains("DE89370400440532013000"))
    }

    @Test func theDevicePromptFollowsTheArabicLanguage() async {
        await harness.reachReview()
        harness.signer.script(.cancelled)
        await model.confirm(locale: Locale(identifier: "ar"))
        #expect((harness.signer.reasons.first ?? "").contains("إرسال"))
    }

    @Test(arguments: [
        (SignerProblem.cancelled, FlowNotice?.none), (.notRecognised, .notApproved(.notRecognised)),
        (.lockedOut, .notApproved(.lockedOut)), (.notEnrolled, .notApproved(.notEnrolled)),
        (.noHardware, .notApproved(.noHardware)), (.failed, .notApproved(.failed))
    ])
    func aRefusedDeviceCheckSendsNothing(problem: SignerProblem, notice: FlowNotice?) async {
        await harness.reachReview()
        harness.signer.script(problem)
        await model.confirm(locale: harness.english)
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
        #expect(model.notice == notice)
        guard case .awaitingAuth = model.state else { Issue.record("left the review"); return }
        #expect(!model.isBusy)
    }

    @Test func tappingConfirmTwiceAsksOnceAndSendsOnce() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.success(receipt())] }
        harness.signer.hold()
        let first = Task { await model.confirm(locale: harness.english) }
        while !harness.signer.isWaiting { await Task.yield() }
        await model.confirm(locale: harness.english)
        await model.confirm(locale: harness.english)
        #expect(harness.signer.reasons.count == 1)
        harness.signer.release()
        await first.value
        #expect(harness.repository.snapshot.submittedKeys.count == 1)
    }

    @Test func aFieldChangedWhileThePromptIsOpenSendsNothing() async {
        await harness.reachReview()
        harness.signer.hold()
        let confirming = Task { await model.confirm(locale: harness.english) }
        while !harness.signer.isWaiting { await Task.yield() }
        model.apply(.edited(draft(amount: "999.00")))
        harness.signer.release()
        await confirming.value
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
        #expect(model.notice == .changedWhileConfirming)
        guard case .draft = model.state else { Issue.record("not back on the form"); return }
    }

    @Test func changingTheAmountAfterwardsAsksForFaceIDAgainWithTheNewAmount() async {
        await harness.reachReview()
        harness.signer.script(.cancelled, .cancelled)
        await model.confirm(locale: harness.english)
        model.backToEdit()
        model.draft.amountText = "55.00"
        harness.repository.set { $0.quotes = [.success(quote("qt_2", debit: "55.00"))] }
        await model.review()
        await model.confirm(locale: harness.english)
        #expect(harness.signer.reasons.count == 2)
        #expect(harness.signer.reasons[0].contains("€100.00"))
        #expect(harness.signer.reasons[1].contains("€55.00"))
    }

    // MARK: Failures

    @Test func aRefusalKeepsTheFormSoItCanBeFixed() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.failure(.rejected(.insufficientFunds))] }
        await model.confirm(locale: harness.english)
        guard case .failed(.rejected(.insufficientFunds, _)) = model.state else { Issue.record("not refused"); return }
        #expect(harness.refreshed.times == 0)
        model.dismissFailure()
        #expect(model.draft.amountText == "100.00")
        #expect(model.draft.recipientName == "Alex Example")
    }

    @Test func aConflictRefreshesThePriceAndNeedsANewConfirmationWithANewKey() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.conflict(quoteExpired: false)), .success(receipt())]
            $0.quotes = [.success(quote("qt_2"))]
        }
        await model.confirm(locale: harness.english)
        guard case let .awaitingAuth(fresh) = model.state else { Issue.record("not back in review"); return }
        #expect(fresh.quote.id == "qt_2")
        #expect(model.notice == .balanceChanged)
        #expect(harness.refreshed.times == 1)
        #expect(harness.repository.snapshot.submittedKeys.count == 1)
        await model.confirm(locale: harness.english)
        #expect(harness.repository.snapshot.submittedKeys.count == 2)
        #expect(Set(harness.repository.snapshot.submittedKeys).count == 2)
        #expect(model.state == .pending(receipt()))
    }

    @Test func anExpiredQuoteIsSaidInItsOwnWords() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.conflict(quoteExpired: true))]
            $0.quotes = [.success(quote("qt_2"))]
        }
        await model.confirm(locale: harness.english)
        #expect(model.notice == .quoteExpired)
    }

    @Test func aConflictWhoseNewPriceCannotBeFetchedGoesBackToTheForm() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.failure(.conflict(quoteExpired: false))] }
        await model.confirm(locale: harness.english)
        guard case .draft = model.state else { Issue.record("not on the form"); return }
        #expect(model.notice == .balanceChanged)
    }

    @Test func aTransferThatNeverLeftTheDeviceGoesBackToTheReview() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.failure(.notSent(.offline))] }
        await model.confirm(locale: harness.english)
        guard case .awaitingAuth = model.state else { Issue.record("not in review"); return }
        #expect(model.notice == .notSent(.offline))
    }
}
