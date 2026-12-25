import Core
import Foundation
import Synchronization
@testable import Transfers

/// A scripted device check that remembers what it was asked and can be held open.
final class FakeOwner: Sendable {
    private let results = Mutex<[OwnerCheckResult]>([])
    private let asked = Mutex<[String]>([])
    private let gate = Mutex<CheckedContinuation<Void, Never>?>(nil)
    private let holdNext = Mutex(false)

    func script(_ values: OwnerCheckResult...) {
        results.withLock { $0 = values }
    }

    /// The next check waits until `release()`.
    func hold() {
        holdNext.withLock { $0 = true }
    }

    func release() {
        gate.withLock { $0 }?.resume()
        gate.withLock { $0 = nil }
    }

    var reasons: [String] { asked.withLock { $0 } }
    var isWaiting: Bool { gate.withLock { $0 != nil } }

    func check(_ reason: String) async -> OwnerCheckResult {
        asked.withLock { $0.append(reason) }
        if holdNext.withLock({ let was = $0; $0 = false; return was }) {
            await withCheckedContinuation { continuation in gate.withLock { $0 = continuation } }
        }
        return results.withLock { $0.isEmpty ? .passed : $0.removeFirst() }
    }
}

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
    let owner = FakeOwner()
    let refreshed = SlowApp()
    let keys = KeyMaker()
    let sent: FakeSentTransferStore

    init(
        accounts: [TransferAccount] = [mainAccount, travelAccount], schedule: PollSchedule = .standard,
        leftBehind: SentTransfer? = nil,
        sleep: @escaping @Sendable (Duration) async throws -> Void = { _ in await Task.yield() }
    ) {
        let repository = repository
        let owner = owner
        let refreshed = refreshed
        let keys = keys
        let log = log
        let sent = FakeSentTransferStore(leftBehind)
        self.sent = sent
        model = TransferFlowViewModel(
            quote: QuoteTransferUseCase(validate: ValidateTransferUseCase(), repository: repository),
            submit: SubmitTransferUseCase(repository: repository, sent: sent, now: { moment }),
            poll: PollTransferStatusUseCase(repository: repository, schedule: schedule, sleep: sleep),
            accounts: { accounts },
            confirmOwner: { await owner.check($0) },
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
    }

    var english: Locale { Locale(identifier: "en") }
}
