@testable import Auth
import Core
import Foundation
import Testing

struct AppLockActionTests {
    // MARK: Unlock

    @Test func unlocksWhenTheOwnerIsConfirmedAndShowsTheReason() async {
        let owner = FakeDeviceOwner()
        let result = await UnlockAppUseCase(authenticator: owner).execute(reason: "Unlock Moneta")
        #expect(result == .unlocked)
        #expect(owner.reasons == ["Unlock Moneta"])
    }

    @Test(arguments: [DeviceOwnerFailure.cancelled, .failed, .unavailable])
    func staysLockedWhenTheCheckDoesNotPass(failure: DeviceOwnerFailure) async {
        let owner = FakeDeviceOwner(result: .failure(failure))
        #expect(await UnlockAppUseCase(authenticator: owner).execute(reason: "r") == .stayLocked(failure))
    }

    @Test func aDeviceWithoutAPasscodeCannotBeLockedOut() async {
        let owner = FakeDeviceOwner(result: .failure(.noPasscode))
        #expect(await UnlockAppUseCase(authenticator: owner).execute(reason: "r") == .unlocked)
    }

    // MARK: Turning the lock on and off

    private func setter(
        _ lock: FakeAppLockRepository,
        _ owner: FakeDeviceOwner = FakeDeviceOwner()
    ) -> SetAppLockUseCase {
        SetAppLockUseCase(repository: lock, authenticator: owner)
    }

    @Test func turnsTheLockOnOnlyAfterTheOwnerIsConfirmed() async {
        let lock = FakeAppLockRepository()
        let owner = FakeDeviceOwner()
        let result = await setter(lock, owner).execute(enabled: true, reason: "Turn on the lock")
        #expect(result == .changed(isEnabled: true))
        #expect(owner.reasons == ["Turn on the lock"])
        #expect(lock.writes == [true])
    }

    @Test(arguments: [DeviceOwnerFailure.cancelled, .failed, .noPasscode, .unavailable])
    func doesNotTurnTheLockOnWhenTheCheckDoesNotPass(failure: DeviceOwnerFailure) async {
        let lock = FakeAppLockRepository()
        let result = await setter(lock, FakeDeviceOwner(result: .failure(failure))).execute(enabled: true, reason: "r")
        #expect(result == .notChanged(failure))
        #expect(lock.writes.isEmpty)
        #expect(!lock.enabled)
    }

    @Test func reportsAFailureToSaveAndLeavesTheLockOff() async {
        let lock = FakeAppLockRepository()
        lock.failWrites()
        let result = await setter(lock).execute(enabled: true, reason: "r")
        #expect(result == .failed(.unknown))
        #expect(!lock.enabled)
    }

    @Test func turningTheLockOffAsksForNothingBecauseThePersonIsAlreadyInsideTheApp() async {
        let lock = FakeAppLockRepository(enabled: true)
        let owner = FakeDeviceOwner()
        let result = await setter(lock, owner).execute(enabled: false, reason: "r")
        #expect(result == .changed(isEnabled: false))
        #expect(owner.reasons.isEmpty)
        #expect(lock.writes == [false])
    }

    @Test func reportsAFailureToTurnTheLockOff() async {
        let lock = FakeAppLockRepository(enabled: true)
        lock.failWrites()
        #expect(await setter(lock).execute(enabled: false, reason: "r") == .failed(.unknown))
        #expect(lock.enabled)
    }

    // MARK: Reading the setting

    @Test func describesTheSettingForTheToggle() throws {
        let repository = FakeAppLockRepository(enabled: true)
        let owner = FakeDeviceOwner(availability: .available(.touchID))
        let setting = try LoadAppLockSettingUseCase(repository: repository, authenticator: owner).execute().get()
        #expect(setting == AppLockSetting(isEnabled: true, availability: .available(.touchID)))
        #expect(setting.canEnable)
    }

    @Test(arguments: [DeviceOwnerAvailability.noPasscode, .unavailable])
    func theToggleCannotBeTurnedOnWithoutADeviceOwnerCheck(availability: DeviceOwnerAvailability) throws {
        let owner = FakeDeviceOwner(availability: availability)
        let setting = try LoadAppLockSettingUseCase(repository: FakeAppLockRepository(), authenticator: owner)
            .execute().get()
        #expect(!setting.canEnable)
    }

    @Test func anUnreadableSettingIsAnErrorNotAnOffToggle() {
        let repository = FakeAppLockRepository()
        repository.failReads()
        let result = LoadAppLockSettingUseCase(repository: repository, authenticator: FakeDeviceOwner()).execute()
        #expect(result == .failure(.unknown))
    }
}
