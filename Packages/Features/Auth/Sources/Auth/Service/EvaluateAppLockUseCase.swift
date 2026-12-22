/// Decides when the app asks the owner to unlock it.
struct EvaluateAppLockUseCase {
    let repository: any AppLockRepository
    let authenticator: any DeviceOwnerAuthenticating
    /// Only a debug UI test build ever passes another value (see `AuthConfiguration`).
    var timeout: Duration = AppLockPolicy.timeout

    /// Whether to lock when the app comes back from the background.
    func shouldLockOnReturn(elapsedInBackground: Duration) -> Bool {
        AppLockPolicy.shouldLock(
            enabled: isEnforced(), elapsedInBackground: elapsedInBackground, timeout: timeout
        )
    }

    /// Whether a fresh launch starts locked.
    func startsLocked(hasSession: Bool) -> Bool {
        AppLockPolicy.startsLocked(enabled: isEnforced(), hasSession: hasSession)
    }

    /// The lock only counts when the device can check its owner: with no passcode nothing could
    /// unlock the app, and nothing protects the phone either. If the setting cannot be read the
    /// answer is "on", because an error in a security check must not open the app.
    private func isEnforced() -> Bool {
        if authenticator.availability() == .noPasscode { return false }
        do {
            return try repository.isEnabled()
        } catch {
            return true
        }
    }
}
