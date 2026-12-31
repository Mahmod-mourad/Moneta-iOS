import Core
import Foundation
import MonetaNetworking
import SwiftUI

/// The public entry point of the Transfers feature. One instance serves one signed-in person.
@MainActor
public final class TransfersModule {
    private let flow: TransferFlowViewModel
    private let makeSent: (String) -> SentTransferViewModel
    let door: SessionDoor

    /// - Parameters:
    ///   - client: Sends requests with the person's session.
    ///   - folder: The person's folder. A transfer is saved there until the bank has answered. Without a folder nothing
    ///     is sent.
    ///   - accounts: The accounts to send from, with balances as the server has them now.
    ///   - signer: The key of this phone. A transfer is only sent with its signature.
    ///   - onBalancesChanged: Called when a transfer is accepted, when it settles, and when the server says that a
    ///     balance has moved, so Home and the transaction list can load again. The transfer screen does not wait for
    /// it.
    ///   - onResult: Told what came of a transfer (`TransferResult`). It gets no amount, name or account.
    public convenience init(
        client: APIClient,
        folder: URL?,
        signer: any TransferSigner,
        accounts: @escaping @Sendable () async throws -> [TransferAccount],
        onBalancesChanged: @escaping @Sendable () async -> Void,
        onResult: @escaping @MainActor (TransferResult) -> Void = { _ in }
    ) {
        let door = SessionDoor()
        self.init(
            repository: RemoteTransfersRepository(client: client, door: door),
            sent: FileSentTransferStore(folder: folder), signer: signer, door: door, accounts: accounts,
            onBalancesChanged: onBalancesChanged,
            schedule: .standard, sleep: { try await Task.sleep(for: $0) }, makeKey: { .generate() },
            onResult: onResult
        )
    }

    init(
        repository: any TransfersRepository,
        sent: any SentTransferStore,
        signer: any TransferSigner,
        door: SessionDoor = SessionDoor(),
        accounts: @escaping @Sendable () async throws -> [TransferAccount],
        onBalancesChanged: @escaping @Sendable () async -> Void,
        schedule: PollSchedule,
        sleep: @escaping @Sendable (Duration) async throws -> Void,
        makeKey: @escaping @Sendable () -> IdempotencyKey,
        onResult: @escaping @MainActor (TransferResult) -> Void
    ) {
        self.door = door
        let poll = PollTransferStatusUseCase(repository: repository, schedule: schedule, sleep: sleep)
        makeSent = {
            SentTransferViewModel(id: $0, repository: repository, poll: poll, onBalancesChanged: onBalancesChanged)
        }
        flow = TransferFlowViewModel(
            quote: QuoteTransferUseCase(validate: ValidateTransferUseCase(), repository: repository),
            submit: SubmitTransferUseCase(repository: repository, sent: sent),
            approve: ApproveTransferUseCase(signer: signer, repository: repository),
            poll: poll, accounts: accounts, onBalancesChanged: onBalancesChanged,
            makeKey: makeKey, onResult: onResult
        )
    }

    /// The session is over. Nothing is asked or sent any more, so that no transfer goes on in the session of whoever
    /// signs in next.
    public func close() { door.close() }

    /// The same person signed in again.
    public func reopen() { door.open() }

    /// True while the bank has not said what became of a transfer.
    public var needsAttention: Bool { flow.hasUnanswered }

    /// Asks the bank about a transfer that had no answer when the app was closed. It sends nothing.
    public func settleUnanswered() async { await flow.settleUnanswered() }

    /// The button on Home that leads to the flow.
    public func makeEntry(onOpen: @escaping () -> Void) -> some View {
        Button(action: onOpen) { Text("transfers.result.new", bundle: .module) }
            .buttonStyle(.ds(.primary))
            .accessibilityIdentifier("transfers.entry")
    }

    /// The whole transfer flow: form, review, confirmation and result.
    public func makeFlow() -> some View {
        TransferFlowView(viewModel: flow)
    }

    /// One transfer that was sent earlier, for a push that says it has ended.
    public func makeSentTransfer(_ link: TransferLink) -> some View {
        SentTransferView(viewModel: makeSent(link.id)).id(link.id)
    }
}
