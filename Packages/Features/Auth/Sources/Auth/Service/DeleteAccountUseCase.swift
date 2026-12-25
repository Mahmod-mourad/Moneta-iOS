import Core

enum DeleteAccountResult: Equatable, Sendable {
    /// The server confirmed it, and this device has no session any more.
    case deleted
    /// The server does not know the session. The account may be gone already, for example because the answer to an
    /// earlier try was lost. This device is cleared, but nothing is claimed about the server.
    case sessionEnded
    case refused(DeletionRefusal)
    /// The server did not confirm it, so the account may still exist. Nothing was removed from this device yet: when the
    /// session turns out to be gone, ``LeaveUseCase`` does the rest.
    case failed(AppError)
}

/// Deletes the account on the server, and only then the session on this device.
struct DeleteAccountUseCase {
    let repository: any AuthRepository
    let lock: any AppLockRepository
    let leave: LeaveUseCase

    /// - Throws: only `CancellationError`.
    func execute(password: String) async throws -> DeleteAccountResult {
        leave.begin(.deleteAccount)
        do {
            try await repository.deleteAccount(password: password)
        } catch let refusal as DeletionRefusal {
            leave.forget()
            return .refused(refusal)
        } catch {
            let failure = try appError(from: error)
            guard failure == .sessionExpired else { return .failed(failure) }
            await clearDevice()
            return .sessionEnded
        }
        await clearDevice()
        return .deleted
    }

    /// The tokens are worthless by now. A Keychain that cannot remove them must not read as "not deleted".
    private func clearDevice() async {
        let logger = AppLogger.make(category: "auth")
        do { try await repository.clearSession() } catch {
            logger.error("The session could not be cleared after an account was deleted")
        }
        // On its own, so that the next person never gets the lock of the last one.
        do { try lock.setEnabled(false) } catch {
            logger.error("The app lock could not be turned off after an account was deleted")
        }
    }
}
