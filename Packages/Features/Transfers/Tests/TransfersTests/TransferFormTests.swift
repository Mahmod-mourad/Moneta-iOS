import Core
import Foundation
import Synchronization
import Testing
@testable import Transfers

/// What happens on the form while something still loads.
@MainActor
struct TransferFormTests {
    let harness = Harness()
    var model: TransferFlowViewModel { harness.model }

    @Test func theMessageGoesAwayWhenTheRetryWorks() async {
        let answers = Mutex<[Result<[TransferAccount], AppError>]>([.failure(.offline), .success([mainAccount])])
        let retried = TransferFlowViewModel(
            quote: model.quote, submit: model.submit, poll: model.poll,
            accounts: { try answers.withLock { $0.removeFirst() }.get() }, confirmOwner: { _ in .passed },
            onBalancesChanged: {}
        )
        await retried.loadAccounts()
        #expect(retried.notice == .accountsFailed(.offline))
        await retried.loadAccounts()
        #expect(retried.accountsLoad == .loaded)
        #expect(retried.notice == nil)
    }

    @Test func loadingTheAccountsAgainKeepsAMessageAboutSomethingElse() async {
        await model.loadAccounts()
        model.notice = .balanceChanged
        await model.loadAccounts()
        #expect(model.notice == .balanceChanged)
    }

    /// The price on its way is for the old amount. Showing it would drop the new amount without a word.
    @Test func anEditWhileThePriceLoadsIsKept() async {
        await model.loadAccounts()
        model.draft = draft(amount: "100.00")
        harness.repository.set {
            $0.quotes = [.success(quote()), .success(quote("qt_2", debit: "150.00"))]
            $0.beforeQuote = { [model] in await MainActor.run { model.draft.amountText = "150.00" } }
        }
        await model.review()
        guard case .draft = model.state else { Issue.record("shows the price of the old amount"); return }
        #expect(model.draft.amountText == "150.00")
        #expect(!model.isBusy)
        await model.review()
        guard case let .awaitingAuth(review) = model.state else { Issue.record("not in review"); return }
        #expect(review.draft.amountText == "150.00")
        #expect(review.quote.id == "qt_2")
    }
}
