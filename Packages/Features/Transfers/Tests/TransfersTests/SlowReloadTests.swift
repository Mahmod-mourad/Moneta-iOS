import Foundation
import Testing
@testable import Transfers

/// Home, the list and the budgets load again after a transfer. That can take long, and the transfer does not wait.
@MainActor
struct SlowReloadTests {
    let harness = Harness()
    var model: TransferFlowViewModel { harness.model }

    @Test func aConflictShowsTheNewPriceWhileTheRestOfTheAppStillLoads() async {
        await harness.reachReview()
        harness.repository.set {
            $0.submits = [.failure(.conflict(quoteExpired: false)), .success(receipt())]
            $0.quotes = [.success(quote("qt_2"))]
        }
        harness.refreshed.hold()
        let first = Task { await model.confirm(locale: harness.english) }
        await reloads(1)
        guard case let .awaitingAuth(fresh) = model.state
        else { Issue.record("still sending"); return await finish(first) }
        #expect(fresh.quote.id == "qt_2")
        #expect(model.notice == .balanceChanged)
        #expect(!model.isBusy)

        let second = Task { await model.confirm(locale: harness.english) }
        await reloads(2)
        #expect(model.state == .pending(receipt()))
        #expect(harness.repository.snapshot.submittedKeys.count == 2)
        await finish(first, second)
    }

    @Test func anAcceptedTransferLeavesTheScreenFreeWhileTheRestOfTheAppStillLoads() async {
        await harness.reachReview()
        harness.repository.set { $0.submits = [.success(receipt())] }
        harness.refreshed.hold()
        let sending = Task { await model.confirm(locale: harness.english) }
        await reloads(1)
        #expect(model.state == .pending(receipt()))
        #expect(!model.isBusy)
        await finish(sending)
    }

    private func reloads(_ times: Int) async {
        for _ in 0 ..< 10000 where harness.refreshed.times < times { await Task.yield() }
        #expect(harness.refreshed.times == times)
    }

    private func finish(_ tasks: Task<Void, Never>...) async {
        harness.refreshed.release()
        for task in tasks { await task.value }
    }
}
