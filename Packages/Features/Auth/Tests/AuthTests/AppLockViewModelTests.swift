@testable import Auth
import Foundation
import Testing

@MainActor
struct AppLockViewModelTests {
    /// A monotonic clock the test moves by hand.
    private final class Clock {
        private(set) var now = ContinuousClock.now
        func advance(by duration: Duration) { now += duration }
    }

    private func make(
        lock: FakeAppLockRepository = FakeAppLockRepository(enabled: true),
        owner: any DeviceOwnerAuthenticating = FakeDeviceOwner(),
        clock: Clock = Clock()
    ) -> AppLockViewModel {
        AppLockViewModel(
            evaluate: EvaluateAppLockUseCase(repository: lock, authenticator: owner),
            unlock: UnlockAppUseCase(authenticator: owner),
            now: { clock.now }
        )
    }

    /// An unlocked, signed-in app, ready to be sent to the background.
    private func makeOpen(clock: Clock, enabled: Bool = true) -> AppLockViewModel {
        let lock = FakeAppLockRepository(enabled: enabled)
        let model = make(lock: lock, clock: clock)
        model.sessionEnded()
        return model
    }

    private func leaveAndReturn(_ model: AppLockViewModel, after: Duration, clock: Clock, isSignedIn: Bool = true) {
        model.activityChanged(to: .inactive, isSignedIn: isSignedIn)
        model.activityChanged(to: .background, isSignedIn: isSignedIn)
        clock.advance(by: after)
        model.activityChanged(to: .inactive, isSignedIn: isSignedIn)
        model.activityChanged(to: .active, isSignedIn: isSignedIn)
    }

    // MARK: Launch

    @Test func aLaunchWithTheLockOnStartsLocked() {
        #expect(make().isLocked)
    }

    @Test func aLaunchWithTheLockOffStartsOpen() {
        #expect(!make(lock: FakeAppLockRepository(enabled: false)).isLocked)
    }

    @Test func aLaunchOnADeviceWithoutAPasscodeStartsOpen() {
        #expect(!make(owner: FakeDeviceOwner(availability: .noPasscode)).isLocked)
    }

    @Test func aLaunchWithAnUnreadableSettingStartsLocked() {
        let lock = FakeAppLockRepository(enabled: false)
        lock.failReads()
        #expect(make(lock: lock).isLocked)
    }

    @Test func aLaunchThatFindsNoSessionIsNotLocked() {
        let model = make()
        model.sessionEnded()
        #expect(!model.isLocked)
    }

    // MARK: Coming back

    @Test(arguments: [
        (away: Duration.milliseconds(29999), locks: false),
        (away: .seconds(30), locks: true),
        (away: .seconds(3600), locks: true)
    ])
    func locksAfterThirtySecondsInTheBackground(away: Duration, locks: Bool) {
        let clock = Clock()
        let model = makeOpen(clock: clock)
        leaveAndReturn(model, after: away, clock: clock)
        #expect(model.isLocked == locks)
    }

    @Test func beingInactiveWithoutGoingToTheBackgroundNeverLocks() {
        let clock = Clock()
        let model = makeOpen(clock: clock)
        model.activityChanged(to: .inactive, isSignedIn: true)
        clock.advance(by: .seconds(600))
        model.activityChanged(to: .active, isSignedIn: true)
        #expect(!model.isLocked)
    }

    @Test func eachTripIsTimedOnItsOwn() {
        let clock = Clock()
        let model = makeOpen(clock: clock)
        leaveAndReturn(model, after: .seconds(20), clock: clock)
        leaveAndReturn(model, after: .seconds(20), clock: clock)
        #expect(!model.isLocked)
    }

    @Test func peekingAtTheAppSwitcherDoesNotRestartTheTimer() {
        let clock = Clock()
        let model = makeOpen(clock: clock)
        model.activityChanged(to: .background, isSignedIn: true)
        clock.advance(by: .seconds(20))
        model.activityChanged(to: .inactive, isSignedIn: true)
        model.activityChanged(to: .background, isSignedIn: true)
        clock.advance(by: .seconds(20))
        model.activityChanged(to: .active, isSignedIn: true)
        #expect(model.isLocked)
    }

    @Test func theSignInScreenIsNeverLocked() {
        let clock = Clock()
        let model = makeOpen(clock: clock)
        leaveAndReturn(model, after: .seconds(600), clock: clock, isSignedIn: false)
        #expect(!model.isLocked)
    }

    @Test func turningTheLockOffStopsItLocking() {
        let clock = Clock()
        let model = makeOpen(clock: clock, enabled: false)
        leaveAndReturn(model, after: .seconds(600), clock: clock)
        #expect(!model.isLocked)
    }

    // MARK: Privacy cover

    @Test(arguments: [AppActivity.inactive, .background])
    func coversTheScreenWhenTheAppIsNotActive(activity: AppActivity) {
        let model = make()
        model.activityChanged(to: activity, isSignedIn: true)
        #expect(model.isCovered)
        model.activityChanged(to: .active, isSignedIn: true)
        #expect(!model.isCovered)
    }

    /// A sheet waits a moment before it shows its content again, but only then.
    @Test(arguments: [true, false]) func saysWhetherItMayLockOnTheWayBack(isLockOn: Bool) {
        let model = make(lock: FakeAppLockRepository(enabled: isLockOn))
        model.activityChanged(to: .background, isSignedIn: true)
        #expect(model.mayLockOnReturn == isLockOn)
    }

    @Test func coversEvenWithTheLockOff() {
        let model = make(lock: FakeAppLockRepository(enabled: false))
        model.activityChanged(to: .inactive, isSignedIn: true)
        #expect(model.isCovered)
    }

    @Test func doesNotCoverTheSignInScreen() {
        let model = make()
        model.activityChanged(to: .inactive, isSignedIn: false)
        #expect(!model.isCovered)
    }

    // MARK: Unlocking

    @Test func theFirstPromptIsAutomaticAndOnlyOnce() async {
        let owner = FakeDeviceOwner(result: .failure(.cancelled))
        let model = make(owner: owner)
        await model.promptOnce(reason: "Unlock Moneta")
        await model.promptOnce(reason: "Unlock Moneta")
        #expect(owner.reasons == ["Unlock Moneta"])
        #expect(model.isLocked)
        #expect(model.notice == nil)
    }

    @Test func theButtonCanAskAgain() async {
        let owner = FakeDeviceOwner(result: .failure(.cancelled))
        let model = make(owner: owner)
        await model.promptOnce(reason: "r")
        await model.unlock(reason: "r")
        #expect(owner.reasons.count == 2)
    }

    @Test func aNewLockPromptsAutomaticallyAgain() async {
        let clock = Clock()
        let owner = FakeDeviceOwner()
        let model = make(owner: owner, clock: clock)
        await model.promptOnce(reason: "r")
        leaveAndReturn(model, after: .seconds(30), clock: clock)
        await model.promptOnce(reason: "r")
        #expect(owner.reasons.count == 2)
    }

    @Test func passingTheCheckUnlocks() async {
        let model = make()
        await model.unlock(reason: "r")
        #expect(!model.isLocked)
        #expect(model.notice == nil)
    }

    @Test(arguments: [
        (failure: DeviceOwnerFailure.failed, notice: LockNotice.failed),
        (failure: .unavailable, notice: .unavailable)
    ])
    func aFailedCheckStaysLockedAndSaysWhy(failure: DeviceOwnerFailure, notice: LockNotice) async {
        let model = make(owner: FakeDeviceOwner(result: .failure(failure)))
        await model.unlock(reason: "r")
        #expect(model.isLocked)
        #expect(model.notice == notice)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSecondUnlockWhileThePromptIsUpDoesNothing() async {
        let gate = AsyncGate()
        let owner = GatedDeviceOwner(gate: gate)
        let model = make(owner: owner)
        let first = Task { await model.unlock(reason: "r") }
        await waitUntil { model.isUnlocking }
        let second = Task { await model.unlock(reason: "r") }
        try? await Task.sleep(for: .milliseconds(100))
        await gate.open()
        await first.value
        await second.value
        #expect(owner.prompts == 1)
        #expect(!model.isLocked)
    }
}
