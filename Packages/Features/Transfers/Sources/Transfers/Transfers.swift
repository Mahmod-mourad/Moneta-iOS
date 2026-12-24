import Core
import Foundation
import MonetaNetworking
import SwiftUI

/// The public entry point of the Transfers feature. One instance serves one signed-in person.
@MainActor
public final class TransfersModule {
    private let flow: TransferFlowViewModel

    /// - Parameters:
    ///   - client: Sends requests with the person's session.
    ///   - accounts: The accounts to send from, with balances as the server has them now.
    ///   - confirmOwner: Shows the device check (Face ID, Touch ID or passcode) with the given text under
    ///     it. A transfer is only sent after `.passed`.
    ///   - onBalancesChanged: Called when a transfer is accepted and again when it settles, so Home
    ///     and the transaction list can load again.
    ///   - onResult: Told what came of a transfer (`TransferResult`). It gets no amount, name or account.
    public convenience init(
        client: APIClient,
        accounts: @escaping @Sendable () async throws -> [TransferAccount],
        confirmOwner: @escaping @Sendable (String) async -> OwnerCheckResult,
        onBalancesChanged: @escaping @Sendable () async -> Void,
        onResult: @escaping @MainActor (TransferResult) -> Void = { _ in }
    ) {
        self.init(
            repository: RemoteTransfersRepository(client: client), accounts: accounts,
            confirmOwner: confirmOwner, onBalancesChanged: onBalancesChanged,
            schedule: .standard, sleep: { try await Task.sleep(for: $0) }, makeKey: { .generate() },
            onResult: onResult
        )
    }

    init(
        repository: any TransfersRepository,
        accounts: @escaping @Sendable () async throws -> [TransferAccount],
        confirmOwner: @escaping @Sendable (String) async -> OwnerCheckResult,
        onBalancesChanged: @escaping @Sendable () async -> Void,
        schedule: PollSchedule,
        sleep: @escaping @Sendable (Duration) async throws -> Void,
        makeKey: @escaping @Sendable () -> IdempotencyKey,
        onResult: @escaping @MainActor (TransferResult) -> Void
    ) {
        flow = TransferFlowViewModel(
            quote: QuoteTransferUseCase(validate: ValidateTransferUseCase(), repository: repository),
            submit: SubmitTransferUseCase(repository: repository),
            poll: PollTransferStatusUseCase(repository: repository, schedule: schedule, sleep: sleep),
            accounts: accounts, confirmOwner: confirmOwner, onBalancesChanged: onBalancesChanged,
            makeKey: makeKey, onResult: onResult
        )
    }

    /// The whole transfer flow: form, review, confirmation and result.
    public func makeFlow() -> some View {
        TransferFlowView(viewModel: flow)
    }
}
