import Core

enum DeleteAccountResult: Equatable, Sendable {
    /// The server confirmed it, and this device has no session any more.
    case deleted
    /// The server does not know the session. The account may be gone already, for example because the answer to an
    /// earlier try was lost. This device is cleared, but nothing is claimed about the server.
    case sessionEnded
    case refused(DeletionRefusal)
    /// The server did not confirm it, so the account may still exist. Nothing was removed from this device.
    case failed(AppError)
}

/// Deletes the account on the server, and only then the session on this device.
struct DeleteAccountUseCase {
    let repository: any AuthRepository
    let lock: any AppLockRepository

    /// - Throws: only `CancellationError`.
    func execute(password: String) async throws -> DeleteAccountResult {
        do {
            try await repository.deleteAccount(password: password)
        } catch let refusal as DeletionRefusal {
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
        do {
            try await repository.clearSession()
            try lock.setEnabled(false)
        } catch {
            AppLogger.make(category: "auth").error("The Keychain could not be cleared after an account was deleted")
        }
    }
}
