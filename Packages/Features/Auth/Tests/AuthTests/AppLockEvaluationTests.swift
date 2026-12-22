@testable import Auth
import Foundation
import Testing

struct AppLockEvaluationTests {
    private func useCase(
        enabled: Bool = true,
        availability: DeviceOwnerAvailability = .available(.faceID),
        failReads: Bool = false
    ) -> EvaluateAppLockUseCase {
        let repository = FakeAppLockRepository(enabled: enabled)
        repository.failReads(failReads)
        return EvaluateAppLockUseCase(
            repository: repository,
            authenticator: FakeDeviceOwner(availability: availability)
        )
    }

    // MARK: Coming back from the background

    @Test func locksAtThirtySecondsAndNotBefore() {
        #expect(!useCase().shouldLockOnReturn(elapsedInBackground: .seconds(29)))
        #expect(useCase().shouldLockOnReturn(elapsedInBackground: .seconds(30)))
    }

    @Test func aShorterTimeoutLocksSooner() {
        let short = EvaluateAppLockUseCase(
            repository: FakeAppLockRepository(enabled: true),
            authenticator: FakeDeviceOwner(availability: .available(.faceID)),
            timeout: .seconds(2)
        )
        #expect(!short.shouldLockOnReturn(elapsedInBackground: .seconds(1)))
        #expect(short.shouldLockOnReturn(elapsedInBackground: .seconds(2)))
    }

    @Test func aConfigurationWithoutATimeoutUsesThirtySeconds() {
        #expect(AuthConfiguration(baseURL: URL(filePath: "/"), keychain: UITestingKeychain(scenario: .standard))
            .lockTimeout == .seconds(30))
    }

    @Test func neverLocksWhenTheLockIsOff() {
        #expect(!useCase(enabled: false).shouldLockOnReturn(elapsedInBackground: .seconds(3600)))
    }

    @Test func doesNotLockADeviceThatHasNoPasscodeBecauseNothingCouldUnlockIt() {
        #expect(!useCase(availability: .noPasscode).shouldLockOnReturn(elapsedInBackground: .seconds(3600)))
        #expect(!useCase(availability: .noPasscode).startsLocked(hasSession: true))
    }

    @Test func locksWhenTheCheckCannotRunForAnotherReason() {
        #expect(useCase(availability: .unavailable).shouldLockOnReturn(elapsedInBackground: .seconds(30)))
    }

    @Test func ifTheSettingCannotBeReadItAssumesTheLockIsOn() {
        let unreadable = useCase(enabled: false, failReads: true)
        #expect(unreadable.shouldLockOnReturn(elapsedInBackground: .seconds(30)))
        #expect(unreadable.startsLocked(hasSession: true))
    }

    @Test func anUnreadableSettingStillWaitsForTheTimeout() {
        #expect(!useCase(failReads: true).shouldLockOnReturn(elapsedInBackground: .seconds(29)))
    }

    // MARK: Cold launch

    @Test(arguments: [
        (enabled: true, hasSession: true, locked: true),
        (enabled: true, hasSession: false, locked: false),
        (enabled: false, hasSession: true, locked: false)
    ])
    func aColdLaunchStartsLockedOnlyForASignedInUserWhoTurnedItOn(enabled: Bool, hasSession: Bool, locked: Bool) {
        #expect(useCase(enabled: enabled).startsLocked(hasSession: hasSession) == locked)
    }

    @Test func aReadFailureDoesNotLockSomeoneWhoIsSignedOut() {
        #expect(!useCase(failReads: true).startsLocked(hasSession: false))
    }
}
