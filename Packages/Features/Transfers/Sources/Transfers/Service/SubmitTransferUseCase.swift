import Core

enum SubmitOutcome: Equatable, Sendable {
    case accepted(TransferReceipt)
    case rejected(TransferRejection)
    case conflict(quoteExpired: Bool)
    /// Sent, and still nobody knows if the server has it.
    case unknown
    case notSent(AppError)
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

    /// For the "check status" button: the same lookup, then a resend if the server has nothing.
    func resolve(_ confirmed: ConfirmedTransfer) async -> SubmitOutcome {
        let found: TransferReceipt?
        do {
            found = try await repository.receipt(forKey: confirmed.key)
        } catch {
            return .unknown
        }
        if let found { return .accepted(found) }
        do {
            return try await .accepted(repository.submit(confirmed))
        } catch {
            return Self.outcome(for: error)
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
