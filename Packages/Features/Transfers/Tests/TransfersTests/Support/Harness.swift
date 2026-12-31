import Core
import Foundation
import Synchronization
@testable import Transfers

final class Counter: Sendable {
    private let value = Mutex(0)
    func bump() { value.withLock { $0 += 1 } }
    var times: Int { value.withLock { $0 } }
}

/// Stands in for the rest of the app loading again. It counts the calls and can keep them all waiting.
final class SlowApp: Sendable {
    private struct State {
        var isHeld = false
        var waiting: [CheckedContinuation<Void, Never>] = []
    }

    private let state = Mutex(State())
    private let calls = Counter()

    var times: Int { calls.times }

    func hold() {
        state.withLock { $0.isHeld = true }
    }

    func release() {
        let waiting = state.withLock { state in
            defer { state = State() }
            return state.waiting
        }
        waiting.forEach { $0.resume() }
    }

    func reload() async {
        calls.bump()
        await withCheckedContinuation { continuation in
            let waits = state.withLock { state in
                if state.isHeld { state.waiting.append(continuation) }
                return state.isHeld
            }
            if !waits { continuation.resume() }
        }
    }
}

final class KeyMaker: Sendable {
    private let made = Mutex(0)
    func next() -> IdempotencyKey {
        let number = made.withLock { count -> Int in
            count += 1
            return count
        }
        return IdempotencyKey("key-\(number)-aaaaaaaaaaaaaaaaaaaa")
    }

    var count: Int { made.withLock { $0 } }
}

let mainAccount = TransferAccount(id: "acc_main", name: "Main Account", balance: amount("1000.00"))
let travelAccount = TransferAccount(id: "acc_travel", name: "Travel Card", balance: amount("50.00", .usd))

@MainActor
final class ResultLog {
    var results: [TransferResult] = []
}

/// Lets a scripted wait or answer act on the screen that is waiting for it.
@MainActor
final class Screen {
    var model: TransferFlowViewModel?
}

@MainActor
struct Harness {
    let log = ResultLog()
    let model: TransferFlowViewModel
    let repository = FakeTransfersRepository()
    let signer = FakeSigner()
    let refreshed = SlowApp()
    let keys = KeyMaker()
    let sent: FakeSentTransferStore

    init(
        accounts: [TransferAccount] = [mainAccount, travelAccount], schedule: PollSchedule = .standard,
        leftBehind: SentTransfer? = nil,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { _ in await Task.yield() }
    ) {
        let repository = repository
        let signer = signer
        let refreshed = refreshed
        let keys = keys
        let log = log
        let sent = FakeSentTransferStore(leftBehind)
        self.sent = sent
        model = TransferFlowViewModel(
            quote: QuoteTransferUseCase(validate: ValidateTransferUseCase(), repository: repository),
            submit: SubmitTransferUseCase(repository: repository, sent: sent, now: { moment }),
            approve: ApproveTransferUseCase(signer: signer, repository: repository),
            poll: PollTransferStatusUseCase(repository: repository, schedule: schedule, sleep: sleep),
            accounts: { accounts },
            onBalancesChanged: { await refreshed.reload() },
            makeKey: { keys.next() },
            onResult: { log.results.append($0) }
        )
    }

    /// Fills the form and reaches the review, with a quote ready.
    func reachReview(amountText: String = "100.00", quoteID: String = "qt_1") async {
        repository.set { $0.quotes.append(.success(quote(quoteID))) }
        await model.loadAccounts()
        model.draft.amountText = amountText
        model.draft.recipientName = "Alex Example"
        model.draft.ibanText = validIBAN
        model.draft.reference = "Rent"
        await model.review()
        await model.prepareApproval()
    }

    var english: Locale { Locale(identifier: "en") }
}
