import Core
import Foundation

extension TransferFlowViewModel {
    /// Finds out whether this phone can approve the transfer on the review. One look at a time: two of them could make
    /// two
    /// keys, and the bank would know only one.
    func prepareApproval() async {
        switch approval {
        case .ready, .needsPassword: return
        case .checking, .unavailable, .failed: break
        }
        if preparing == nil {
            preparing = Task {
                approval = await approve.prepare()
                preparing = nil
            }
        }
        await preparing?.value
    }

    /// For the "Try again" button, so it is clear that something happens.
    func prepareApprovalAgain() async {
        approval = .checking
        await prepareApproval()
    }

    /// Brings the key of this phone to the bank. Nothing is sent: the person still has to confirm.
    func setUpApproval(password: String) async {
        guard !isBusy, !password.isEmpty, case let .needsPassword(reason, _) = approval else { return }
        isBusy = true
        defer { isBusy = false }
        approval = await approve.setUp(password: password, because: reason)
    }

    /// Asks for the face or finger and signs what is on the screen. Nil when there is no signature.
    func signature(for shown: TransferReview, key: IdempotencyKey, locale: Locale) async -> TransferApproval? {
        guard case let .ready(keyID) = approval else { return nil }
        let reason = TransferStrings.confirmationReason(for: shown, locale: locale)
        do {
            return try await approve.approve(shown, key: key, keyID: keyID, reason: reason)
        } catch {
            notApproved(error)
            return nil
        }
    }

    private func notApproved(_ problem: SignerProblem) {
        switch problem {
        // The person knows. They closed it.
        case .cancelled: break
        case .keyInvalidated: approval = .needsPassword(.keyInvalidated, problem: nil)
        case .lockedOut, .notEnrolled, .noHardware, .notRecognised, .failed: notice = .notApproved(problem)
        }
    }
}
