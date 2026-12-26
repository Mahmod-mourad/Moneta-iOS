import Observation

/// Where the app is on screen. The gate maps SwiftUI's `ScenePhase` to this.
enum AppActivity: Equatable, Sendable {
    case active
    /// Visible but not receiving input: the app switcher, Control Center, or the Face ID sheet.
    case inactive
    case background
}

/// What the lock screen says after a check that did not pass.
enum LockNotice: Equatable, CaseIterable {
    case failed
    case unavailable

    var key: String {
        switch self {
        case .failed: "auth.lock.notice.failed"
        case .unavailable: "auth.lock.notice.unavailable"
        }
    }

    static var allKeys: [String] { allCases.map(\.key) }
}

/// State for the app lock and the privacy cover (ADR 007). The rules live in the use cases; this
/// remembers when the app left the screen and what to show.
@MainActor
@Observable
final class AppLockViewModel {
    private(set) var isLocked: Bool
    /// Hides the content while the app is not active, so the app switcher shows no balances.
    private(set) var isCovered = false
    /// The app lock was on when the app was left, so it may be locked on the way back.
    private(set) var mayLockOnReturn = false
    private(set) var notice: LockNotice?
    private(set) var isUnlocking = false

    private let evaluate: EvaluateAppLockUseCase
    private let unlockApp: UnlockAppUseCase
    private let now: @MainActor () -> ContinuousClock.Instant
    private var backgroundedAt: ContinuousClock.Instant?
    /// The system prompt opens by itself once for each lock. After that the person taps a button.
    private var hasPrompted = false

    init(
        evaluate: EvaluateAppLockUseCase,
        unlock: UnlockAppUseCase,
        now: @escaping @MainActor () -> ContinuousClock.Instant = { .now }
    ) {
        self.evaluate = evaluate
        unlockApp = unlock
        self.now = now
        // Locked from the first frame, so nothing shows while the saved session is checked. A
        // launch that finds no session calls ``sessionEnded()``.
        isLocked = evaluate.startsLocked(hasSession: true)
    }

    func activityChanged(to activity: AppActivity, isSignedIn: Bool) {
        switch activity {
        case .background:
            // Keep the first time: the app switcher can bounce between inactive and background.
            if backgroundedAt == nil { backgroundedAt = now() }
            mayLockOnReturn = evaluate.startsLocked(hasSession: isSignedIn)
        case .active:
            lockIfAwayTooLong(isSignedIn: isSignedIn)
        case .inactive:
            break
        }
        isCovered = activity != .active && isSignedIn
    }

    /// Signed out: there is nothing to lock.
    func sessionEnded() {
        isLocked = false
        isCovered = false
        notice = nil
        backgroundedAt = nil
        hasPrompted = false
    }

    /// Opens the system prompt the first time the lock screen shows.
    func promptOnce(reason: String) async {
        guard !hasPrompted else { return }
        await unlock(reason: reason)
    }

    /// A second call while the prompt is up does nothing.
    /// - Parameter reason: the text under the prompt, already translated.
    func unlock(reason: String) async {
        guard isLocked, !isUnlocking else { return }
        hasPrompted = true
        isUnlocking = true
        defer { isUnlocking = false }
        notice = nil
        switch await unlockApp.execute(reason: reason) {
        case .unlocked: isLocked = false
        case .stayLocked(.cancelled), .stayLocked(.noPasscode): break
        case .stayLocked(.failed): notice = .failed
        case .stayLocked(.unavailable): notice = .unavailable
        }
    }

    private func lockIfAwayTooLong(isSignedIn: Bool) {
        guard let left = backgroundedAt else { return }
        backgroundedAt = nil
        guard isSignedIn, evaluate.shouldLockOnReturn(elapsedInBackground: now() - left) else { return }
        isLocked = true
        notice = nil
        hasPrompted = false
    }
}
