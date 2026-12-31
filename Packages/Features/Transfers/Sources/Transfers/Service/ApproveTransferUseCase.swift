import Core
import Foundation

/// Whether this phone can approve a transfer right now.
enum ApprovalReadiness: Equatable, Sendable {
    case checking
    case ready(keyID: String)
    /// The bank does not know the key of this phone, and takes a new one only with the password.
    case needsPassword(PasswordReason, problem: PasswordProblem?)
    /// The phone has no key and cannot make one.
    case unavailable(SignerProblem)
    /// The bank could not be asked.
    case failed(AppError)
}

enum PasswordReason: Equatable, Sendable {
    case newKey
    case keyInvalidated
}

enum PasswordProblem: Equatable, Sendable {
    case wrong
    /// The bank gave no answer about the password.
    case notChecked(AppError)
}

/// The key of this phone and what the bank knows of it.
///
/// The bank takes a new key only with the password. So somebody who knows the passcode of the phone and adds their own
/// face still cannot approve a transfer. See ADR 038.
struct ApproveTransferUseCase: Sendable {
    let signer: any TransferSigner
    let repository: any TransfersRepository

    /// Looks for the key of this phone, makes one if there is none, and asks the bank whether it knows it.
    func prepare() async -> ApprovalReadiness {
        await register(password: nil, because: .newKey)
    }

    /// Brings the key of this phone to the bank.
    func setUp(password: String, because reason: PasswordReason) async -> ApprovalReadiness {
        await register(password: password, because: reason)
    }

    /// Asks for the face or finger, and signs exactly this review with this key.
    func approve(
        _ review: TransferReview, key: IdempotencyKey, keyID: String, reason: String
    ) async throws(SignerProblem) -> TransferApproval {
        guard let payload = SigningPayload.make(for: review, key: key) else { throw .failed }
        do {
            let signature = try await signer.sign(payload, reason: reason)
            return TransferApproval(keyID: keyID, signature: signature.base64EncodedString())
        } catch {
            // It will never sign again, so the next look must not find it.
            if error == .keyInvalidated { try? signer.deleteKey() }
            throw error
        }
    }

    private func register(password: String?, because reason: PasswordReason) async -> ApprovalReadiness {
        let publicKey: Data
        do {
            if let known = try await signer.publicKey() {
                publicKey = known
            } else {
                publicKey = try await signer.makeKey()
            }
        } catch {
            return .unavailable(error)
        }
        do {
            return try await .ready(keyID: repository.registerKey(publicKey, password: password))
        } catch {
            switch error {
            case .passwordRequired: return .needsPassword(reason, problem: nil)
            case .wrongPassword: return .needsPassword(reason, problem: .wrong)
            case let .notRegistered(appError):
                return password == nil ? .failed(appError) : .needsPassword(reason, problem: .notChecked(appError))
            }
        }
    }
}
