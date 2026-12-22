import Core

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
    /// The server could not be asked.
    case unavailable
}

/// Sends a confirmed transfer, and settles the question "did it arrive?" when the answer is lost.
///
/// After a timeout or a dropped connection the transfer may exist. So this asks the server by key
/// first, and only if the server never saw the key does it send the same request again, with the
/// same key. A second transfer is impossible either way. See ADR 016.
struct SubmitTransferUseCase: Sendable {
    let repository: any TransfersRepository

    func execute(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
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

    /// After an unknown outcome: ask by key, and send again only if the server never saw it.
    private func resolve(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        switch await checkStatus(confirmed) {
        case let .found(receipt): return .accepted(receipt)
        case .unavailable: return .unknown
        case .notFound: break
        }
        do {
            return try await .accepted(repository.submit(confirmed))
        } catch {
            return Self.outcomeAfterResend(for: error)
        }
    }

    /// The first request may still be in flight on the server, so "not sent" and "conflict" on the
    /// resend prove nothing: the first one could have moved the balance or used the quote. Only a
    /// refusal that names this request is final. Everything else keeps the key and stays unknown.
    private static func outcomeAfterResend(for error: TransferError) -> SubmitOutcome {
        switch error {
        case .notSent, .conflict, .unknownOutcome: .unknown
        case let .rejected(reason): .rejected(reason)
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
