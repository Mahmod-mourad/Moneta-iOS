import Foundation
import Observation

/// One transfer that was sent earlier, as the bank sees it now. It can only look.
@MainActor
@Observable
final class SentTransferViewModel {
    enum State: Equatable {
        case loading
        case shown(TransferReceipt)
        /// The bank knows no such transfer of this person. A link can also come from someone else.
        case missing
        case failed
    }

    private(set) var state: State = .loading
    private(set) var notice: FlowNotice?

    private let id: String
    private let repository: any TransfersRepository
    private let poll: PollTransferStatusUseCase
    private let onBalancesChanged: @Sendable () async -> Void

    init(
        id: String, repository: any TransfersRepository, poll: PollTransferStatusUseCase,
        onBalancesChanged: @escaping @Sendable () async -> Void
    ) {
        self.id = id
        self.repository = repository
        self.poll = poll
        self.onBalancesChanged = onBalancesChanged
    }

    /// Runs in the task of the screen, so leaving it stops the questions.
    func load() async {
        notice = nil
        if case .shown = state {} else { state = .loading }
        do {
            let receipt = try await repository.receipt(id: id)
            state = .shown(receipt)
            guard receipt.status == .pending else { return await onBalancesChanged() }
            await follow(receipt)
        } catch .rejected {
            state = .missing
        } catch {
            // What is on the screen was true a moment ago, so it stays.
            if case .shown = state { notice = .statusUnavailable } else { state = .failed }
        }
    }

    private func follow(_ receipt: TransferReceipt) async {
        let last = try? await poll.execute(receipt) { [weak self] update in await self?.show(update) }
        if last?.status == .pending { notice = .stillPending }
    }

    private func show(_ receipt: TransferReceipt) async {
        state = .shown(receipt)
        if receipt.status != .pending { await onBalancesChanged() }
    }
}
