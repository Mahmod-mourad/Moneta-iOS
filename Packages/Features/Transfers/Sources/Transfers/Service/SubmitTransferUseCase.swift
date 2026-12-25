import Core
import Foundation

enum SubmitOutcome: Equatable, Sendable {
    case accepted(TransferReceipt)
    case rejected(TransferRejection)
    case conflict(quoteExpired: Bool)
    /// Sent, and still nobody knows if the server has it.
    case unknown
    case notSent(AppError)
}

/// What a lookup by key found.
enum StatusCheck: Equatable, Sendable {
    case found(TransferReceipt)
    /// The server answered and has no transfer for this key.
    case notFound
    /// The same answer, too long after it was sent to prove anything: the server may have forgotten the key.
    case forgotten
    /// The server could not be asked.
    case unavailable
}

/// What an earlier run of the app left behind.
enum Unanswered: Equatable, Sendable {
    case none
    case transfer(SentTransfer)
    /// There is one, and it cannot be read.
    case unreadable
}

/// Sends a confirmed transfer, and settles the question "did it arrive?" when the answer is lost.
///
/// After a timeout or a dropped connection the transfer may exist. So this asks the server by key
/// first, and only if the server never saw the key does it send the same request again, with the
/// same key. A second transfer is impossible either way. See ADR 016.
///
/// The transfer is saved on the device before the first request and removed with the answer, so the question can still be
/// asked after the app was closed in between. See ADR 036.
struct SubmitTransferUseCase: Sendable {
    let repository: any TransfersRepository
    let sent: any SentTransferStore
    var now: @Sendable () -> Date = { Date() }

    func execute(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        do {
            try sent.save(SentTransfer(confirmed, sentAt: now()))
        } catch {
            AppLogger.make(category: "transfers").error("A transfer could not be saved, so it was not sent")
            return .notSent(.unknown)
        }
        return await clearingWhenAnswered(send(confirmed))
    }

    func unanswered() async -> Unanswered {
        do {
            return try sent.load().map { .transfer($0) } ?? .none
        } catch {
            AppLogger.make(category: "transfers").error("A transfer without an answer could not be read")
            return .unreadable
        }
    }

    private func clearingWhenAnswered(_ outcome: SubmitOutcome) -> SubmitOutcome {
        if outcome != .unknown { sent.clear() }
        return outcome
    }

    private func send(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        do {
            return try await .accepted(repository.submit(confirmed))
        } catch .unknownOutcome {
            return await resolve(confirmed)
        } catch {
            return Self.outcome(for: error)
        }
    }

    /// For the "check status" button: one lookup by key, nothing is sent.
    func checkStatus(_ confirmed: ConfirmedTransfer) async -> StatusCheck {
        var answer = await lookUp(confirmed)
        if answer == .notFound {
            let saved = try? sent.load()
            if saved?.key != confirmed.key || saved?.provesAbsence(at: now()) != true { answer = .forgotten }
        }
        switch answer {
        case .found, .forgotten: sent.clear()
        case .notFound, .unavailable: break
        }
        return answer
    }

    private func lookUp(_ confirmed: ConfirmedTransfer) async -> StatusCheck {
        do {
            guard let found = try await repository.receipt(forKey: confirmed.key) else { return .notFound }
            // Adopt it only if it is the transfer the person confirmed. Anything else is not an answer.
            let sent = confirmed.review.transfer
            guard found.amount == sent.amount, found.iban == sent.iban.value else { return .unavailable }
            return .found(found)
        } catch {
            return .unavailable
        }
    }

    /// Sends the same request once more, for a key that the server has not seen. Only after ``checkStatus(_:)``.
    func resend(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        await clearingWhenAnswered(sendAgain(confirmed))
    }

    private func sendAgain(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        do {
            return try await .accepted(repository.submit(confirmed))
        } catch {
            return Self.outcomeAfterResend(for: error)
        }
    }

    /// After an unknown outcome: ask by key, and send again only if the server never saw it.
    private func resolve(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        switch await lookUp(confirmed) {
        case let .found(receipt): .accepted(receipt)
        case .unavailable, .forgotten: .unknown
        case .notFound: await sendAgain(confirmed)
        }
    }

    /// The first request may still be waiting at the server, so "not sent" and a changed balance
    /// prove nothing: the first one could be what changed it. A refusal is only final when it is
    /// true for both of them: it names this transfer, or the price has expired and is never taken
    /// again. Everything else keeps the key and stays unknown.
    private static func outcomeAfterResend(for error: TransferError) -> SubmitOutcome {
        switch error {
        case let .rejected(reason): .rejected(reason)
        case .conflict(quoteExpired: true): .conflict(quoteExpired: true)
        case .conflict, .notSent, .unknownOutcome: .unknown
        }
    }

    private static func outcome(for error: TransferError) -> SubmitOutcome {
        switch error {
        case let .rejected(reason): .rejected(reason)
        case let .conflict(expired): .conflict(quoteExpired: expired)
        case .unknownOutcome: .unknown
        case let .notSent(appError): .notSent(appError)
        }
    }
}
