import Core
import Foundation

/// Every way a call about transfers can end badly. The Data layer decides which one it is, because
/// only it knows what the server said and whether the request may have been delivered.
enum TransferError: Error, Equatable, Sendable {
    /// The server refused it and moved no money.
    case rejected(TransferRejection)
    /// 409: the balance moved since the quote, or the quote expired.
    case conflict(quoteExpired: Bool)
    /// A request was sent and the answer never arrived or could not be read. The transfer may exist.
    case unknownOutcome
    /// The request certainly did not create a transfer (no session, rate limited, not built).
    case notSent(AppError)
}

/// What the Transfers feature needs from the server. The Data layer implements it; tests fake it.
protocol TransfersRepository: Sendable {
    func quote(for transfer: ValidatedTransfer) async throws(TransferError) -> Quote
    func submit(_ confirmed: ConfirmedTransfer) async throws(TransferError) -> TransferReceipt
    func receipt(id: String) async throws(TransferError) -> TransferReceipt
    /// The transfer created with this key, or nil when the server never saw it.
    func receipt(forKey key: IdempotencyKey) async throws(TransferError) -> TransferReceipt?
}
