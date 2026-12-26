import Core
import Foundation
import Observation

/// One account the person can send from, as the app hands it to this feature.
public struct TransferAccount: Sendable, Equatable, Identifiable {
    public let id: String
    public let name: String
    public let balance: Money

    public init(id: String, name: String, balance: Money) {
        self.id = id
        self.name = name
        self.balance = balance
    }
}

/// The answer to the device check (Face ID, Touch ID or passcode).
public enum OwnerCheckResult: Sendable, Equatable {
    case passed
    case cancelled
    case failed
    /// No passcode, or the device cannot check. A transfer does not go ahead.
    case unavailable
}

/// What came of a transfer, and nothing else about it, so the app can count results.
public enum TransferResult: Sendable, Equatable {
    case completed
    /// Refused before a transfer existed.
    case refused
    /// Accepted first and turned down later.
    case declined
    /// Sending got no answer. It can happen again when the same transfer is resent, and another result can follow.
    case unknown

    init?(entering state: TransferState, from old: TransferState) {
        guard state.name != old.name else { return nil }
        switch state {
        case .completed: self = .completed
        case .failed(.rejected): self = .refused
        case .failed(.declined): self = .declined
        case .outcomeUnknown: self = .unknown
        case .draft, .awaitingAuth, .submitting, .pending, .cancelled: return nil
        }
    }
}

enum AccountsLoad: Equatable {
    case loading
    case loaded
    case failed
}

/// Drives the whole transfer flow. It owns no rules: the state machine says what may happen next,
/// and the use cases do the work. Everything here is "when the person does X, ask, then move".
@MainActor
@Observable
final class TransferFlowViewModel {
    private(set) var state: TransferState
    /// The fields as typed. The screens bind to this while the state is `draft`.
    var draft: TransferDraft
    private(set) var issues: [TransferField: FieldIssue] = [:]
    private(set) var accounts: [TransferAccount] = []
    private(set) var accountsLoad = AccountsLoad.loading
    /// Set by the flow's own extensions, so it is not `private(set)`. The screens only read it.
    var notice: FlowNotice?
    /// True from the first tap until the work behind it is finished. A second tap does nothing.
    var isBusy = false
    /// Bumped each time a transfer becomes `pending` while the result screen is already showing, so
    /// the screen starts following it. Settling does not bump it, or the poll would cancel itself.
    var trackingRound = 0
    /// One look at the device for a transfer without an answer, however many screens ask for it.
    @ObservationIgnored var restoring: Task<Void, Never>?

    let quote: QuoteTransferUseCase
    let submit: SubmitTransferUseCase
    let poll: PollTransferStatusUseCase
    private let loadAccountList: @Sendable () async throws -> [TransferAccount]
    private let confirmOwner: @Sendable (String) async -> OwnerCheckResult
    let onBalancesChanged: @Sendable () async -> Void
    private let makeKey: @Sendable () -> IdempotencyKey
    private let onResult: @MainActor (TransferResult) -> Void

    init(
        quote: QuoteTransferUseCase,
        submit: SubmitTransferUseCase,
        poll: PollTransferStatusUseCase,
        accounts: @escaping @Sendable () async throws -> [TransferAccount],
        confirmOwner: @escaping @Sendable (String) async -> OwnerCheckResult,
        onBalancesChanged: @escaping @Sendable () async -> Void,
        makeKey: @escaping @Sendable () -> IdempotencyKey = { .generate() },
        onResult: @escaping @MainActor (TransferResult) -> Void = { _ in }
    ) {
        self.onResult = onResult
        self.quote = quote
        self.submit = submit
        self.poll = poll
        loadAccountList = accounts
        self.confirmOwner = confirmOwner
        self.onBalancesChanged = onBalancesChanged
        self.makeKey = makeKey
        let empty = TransferDraft(fromAccountID: "", currency: .eur)
        draft = empty
        state = .draft(empty, notice: nil)
    }

    var selectedAccount: TransferAccount? {
        accounts.first { $0.id == draft.fromAccountID }
    }

    // MARK: Moving through the machine

    /// Applies an event. False when the state does not allow it, which means the screen changed
    /// under a slow task, so the caller just stops.
    @discardableResult
    func apply(_ event: TransferEvent) -> Bool {
        guard let next = try? state.applying(event) else { return false }
        let result = TransferResult(entering: next, from: state)
        state = next
        if let result { onResult(result) }
        if case let .draft(restored, reason) = next {
            draft = restored
            if let reason { notice = FlowNotice(reason) }
        }
        return true
    }

    // MARK: The form

    func loadAccounts(reportFailure: Bool = true) async {
        do {
            accounts = try await loadAccountList()
            accountsLoad = .loaded
            if case .accountsFailed = notice { notice = nil }
            if selectedAccount == nil, let first = accounts.first { select(first) }
        } catch is CancellationError {
            return
        } catch {
            guard reportFailure else { return }
            accountsLoad = .failed
            notice = .accountsFailed(error as? AppError ?? .unknown)
        }
    }

    func select(_ account: TransferAccount) {
        draft.fromAccountID = account.id
        draft.currency = account.balance.currency
    }

    /// Checks the fields, asks the server for a price, and moves to the review.
    func review() async {
        // A new transfer would take the place of one that has no answer yet.
        await restore()
        guard !isBusy, case .draft = state else { return }
        isBusy = true
        defer { isBusy = false }
        notice = nil
        let asked = draft
        apply(.edited(asked))
        switch await quote.execute(asked) {
        case let .invalid(found):
            issues = found
        case let .review(reviewed):
            issues = [:]
            // The fields stay open while the price loads. A price for what was typed before is not shown.
            if draft == asked { apply(.reviewed(reviewed)) }
        case let .failed(error):
            notice = .quoteFailed(Self.appError(from: error))
        }
    }

    // MARK: Leaving the review

    func backToEdit() {
        guard !isBusy, case let .awaitingAuth(current) = state else { return }
        notice = nil
        apply(.edited(current.draft))
    }

    func cancel() {
        guard !isBusy else { return }
        notice = nil
        apply(.cancelled)
    }

    func dismissFailure() {
        notice = nil
        apply(.backToDraft)
    }

    /// A new transfer from the same account. A pending one goes on at the bank and shows up in the transactions.
    func startOver() {
        notice = nil
        issues = [:]
        let fresh = TransferDraft(fromAccountID: draft.fromAccountID, currency: draft.currency)
        apply(.startedOver(fresh))
        draft = fresh
        if let account = selectedAccount { select(account) }
    }

    func askOwner(_ reason: String) async -> OwnerCheckResult {
        await confirmOwner(reason)
    }

    func nextKey() -> IdempotencyKey {
        makeKey()
    }

    static func appError(from error: TransferError) -> AppError {
        if case let .notSent(appError) = error { return appError }
        return .unknown
    }
}
