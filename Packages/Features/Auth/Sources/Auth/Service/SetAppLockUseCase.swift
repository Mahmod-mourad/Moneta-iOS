import Core

/// How a change to the app lock ended.
enum SetAppLockResult: Equatable, Sendable {
    case changed(isEnabled: Bool)
    /// The owner check did not pass, so the lock stays off. Never used for turning the lock off.
    case notChanged(DeviceOwnerFailure)
    /// The choice could not be saved.
    case failed(AppError)
}

/// Turns the app lock on or off.
struct SetAppLockUseCase {
    let repository: any AppLockRepository
    let authenticator: any DeviceOwnerAuthenticating

    /// Turning the lock on needs one successful owner check first, so nobody can switch on a lock
    /// they cannot open. Turning it off asks for nothing: the person is already inside the app.
    func execute(enabled: Bool, reason: String) async -> SetAppLockResult {
        if enabled, case let .failure(failure) = await authenticator.authenticate(reason: reason) {
            return .notChanged(failure)
        }
        do {
            try repository.setEnabled(enabled)
            return .changed(isEnabled: enabled)
        } catch {
            return .failed(error as? AppError ?? .unknown)
        }
    }
}
