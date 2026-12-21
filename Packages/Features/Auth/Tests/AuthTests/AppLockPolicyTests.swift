@testable import Auth
import Testing

struct AppLockPolicyTests {
    @Test func theTimeoutIsThirtySeconds() {
        #expect(AppLockPolicy.timeout == .seconds(30))
    }

    @Test(arguments: [Duration.zero, .seconds(1), .seconds(29), .milliseconds(29999)])
    func staysUnlockedBeforeTheTimeout(elapsed: Duration) {
        #expect(!AppLockPolicy.shouldLock(enabled: true, elapsedInBackground: elapsed))
    }

    @Test(arguments: [Duration.seconds(30), .milliseconds(30001), .seconds(31), .seconds(3600)])
    func locksAtTheTimeoutAndAfterIt(elapsed: Duration) {
        #expect(AppLockPolicy.shouldLock(enabled: true, elapsedInBackground: elapsed))
    }

    @Test(arguments: [Duration.zero, .seconds(30), .seconds(3600)])
    func neverLocksWhenTheLockIsOff(elapsed: Duration) {
        #expect(!AppLockPolicy.shouldLock(enabled: false, elapsedInBackground: elapsed))
    }

    @Test func aNegativeElapsedTimeDoesNotLock() {
        #expect(!AppLockPolicy.shouldLock(enabled: true, elapsedInBackground: .seconds(-5)))
    }

    @Test(arguments: [
        (enabled: true, hasSession: true, locked: true),
        (enabled: true, hasSession: false, locked: false),
        (enabled: false, hasSession: true, locked: false),
        (enabled: false, hasSession: false, locked: false)
    ])
    func aColdLaunchStartsLockedOnlyWhenLockedAndSignedIn(
        enabled: Bool, hasSession: Bool, locked: Bool
    ) {
        #expect(AppLockPolicy.startsLocked(enabled: enabled, hasSession: hasSession) == locked)
    }
}
