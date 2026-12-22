/// When the app asks for Face ID, Touch ID or the passcode again. Pure rules, no LocalAuthentication.
enum AppLockPolicy {
    /// How long the app can stay in the background before it locks. Fixed on purpose (ADR 007).
    static let timeout: Duration = .seconds(30)

    /// Whether to lock when the app comes back. `elapsedInBackground` must come from a monotonic
    /// clock, so changing the device's date does not skip the lock.
    static func shouldLock(enabled: Bool, elapsedInBackground: Duration, timeout: Duration = timeout) -> Bool {
        enabled && elapsedInBackground >= timeout
    }

    /// Whether a fresh launch starts locked: only for a signed-in user who turned the lock on.
    static func startsLocked(enabled: Bool, hasSession: Bool) -> Bool {
        enabled && hasSession
    }
}
