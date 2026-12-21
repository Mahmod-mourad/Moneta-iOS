import Foundation

/// How long to wait before each status check. Short at first, then slower, then it stops.
struct PollSchedule: Sendable, Equatable {
    let delays: [Duration]

    static let standard = PollSchedule(
        delays: [.seconds(1), .seconds(1), .seconds(2), .seconds(2), .seconds(3), .seconds(3)]
            + Array(repeating: .seconds(5), count: 20)
    )
}

/// Checks a pending transfer until the server settles it. It runs inside the caller's task, so
/// cancelling that task (the screen went away) stops it before the next request.
struct PollTransferStatusUseCase: Sendable {
    let repository: any TransfersRepository
    let schedule: PollSchedule
    let sleep: @Sendable (Duration) async throws -> Void

    /// Returns the settled receipt, or the last one seen when the schedule runs out. A failed check
    /// is skipped: the next one may work. Throws only `CancellationError`.
    func execute(
        _ receipt: TransferReceipt,
        onUpdate: @Sendable (TransferReceipt) async -> Void
    ) async throws -> TransferReceipt {
        var latest = receipt
        for delay in schedule.delays {
            try await sleep(delay)
            try Task.checkCancellation()
            guard let next = try? await repository.receipt(id: receipt.id) else { continue }
            try Task.checkCancellation()
            if next != latest { await onUpdate(next) }
            latest = next
            if next.status != .pending { return next }
        }
        return latest
    }
}
