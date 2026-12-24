@testable import Auth
import Core
import Foundation
import Testing

@MainActor
struct AccountSectionViewModelTests {
    private func make(
        lock: FakeAppLockRepository = FakeAppLockRepository(),
        owner: any DeviceOwnerAuthenticating = FakeDeviceOwner(),
        auth: FakeAuthRepository = FakeAuthRepository(),
        onLoggedOut: @escaping @MainActor () -> Void = {}
    ) -> AccountSectionViewModel {
        AccountSectionViewModel(
            loadSetting: LoadAppLockSettingUseCase(repository: lock, authenticator: owner),
            setLock: SetAppLockUseCase(repository: lock, authenticator: owner),
            logout: LogoutUseCase(repository: auth),
            onLoggedOut: onLoggedOut
        )
    }

    // MARK: Reading the setting

    @Test func showsTheSavedSettingAndWhatTheDeviceCanDo() {
        let model = make(lock: FakeAppLockRepository(enabled: true), owner: FakeDeviceOwner(availability: .noPasscode))
        model.load()
        #expect(model.setting == AppLockSetting(isEnabled: true, availability: .noPasscode))
        #expect(model.lockNotice == nil)
    }

    @Test func aSettingThatCannotBeReadIsNotShownAsOff() {
        let lock = FakeAppLockRepository(enabled: true)
        lock.failReads()
        let model = make(lock: lock)
        model.load()
        #expect(model.setting == nil)
        #expect(model.lockNotice == .lockUnreadable)
    }

    @Test func readingAgainAfterAFailureRecovers() {
        let lock = FakeAppLockRepository()
        lock.failReads()
        let model = make(lock: lock)
        model.load()
        lock.failReads(false)
        model.load()
        #expect(model.setting?.isEnabled == false)
        #expect(model.lockNotice == nil)
    }

    @Test func aDeviceWithoutAPasscodeExplainsWhyTheSwitchIsOffAndStaysOff() {
        let model = make(owner: FakeDeviceOwner(availability: .noPasscode))
        model.load()
        #expect(model.shownLockNotice == .noPasscode)
        #expect(!model.canChangeLock)
    }

    @Test func anEnabledLockCanStillBeTurnedOffWhenThePasscodeIsGone() {
        let model = make(lock: FakeAppLockRepository(enabled: true), owner: FakeDeviceOwner(availability: .noPasscode))
        model.load()
        #expect(model.canChangeLock)
        #expect(model.shownLockNotice == nil)
    }

    @Test func aReadyDeviceShowsNoMessageAndAllowsTheSwitch() {
        let model = make()
        model.load()
        #expect(model.shownLockNotice == nil)
        #expect(model.canChangeLock)
    }

    // MARK: Turning the lock on and off

    @Test func turningOnAsksTheOwnerWithTheGivenReasonThenSaves() async {
        let lock = FakeAppLockRepository()
        let owner = FakeDeviceOwner()
        let model = make(lock: lock, owner: owner)
        model.load()
        await model.setLock(enabled: true, reason: "Turn on the app lock")
        #expect(owner.reasons == ["Turn on the app lock"])
        #expect(lock.enabled)
        #expect(model.setting?.isEnabled == true)
        #expect(model.lockNotice == nil)
    }

    @Test func closingThePromptLeavesTheLockOffWithoutAMessage() async {
        let lock = FakeAppLockRepository()
        let model = make(lock: lock, owner: FakeDeviceOwner(result: .failure(.cancelled)))
        model.load()
        await model.setLock(enabled: true, reason: "r")
        #expect(!lock.enabled)
        #expect(model.setting?.isEnabled == false)
        #expect(model.lockNotice == nil)
    }

    @Test(arguments: [
        (failure: DeviceOwnerFailure.failed, notice: AccountNotice.ownerCheckFailed),
        (failure: .noPasscode, notice: .noPasscode),
        (failure: .unavailable, notice: .ownerUnavailable)
    ])
    func aFailedCheckLeavesTheLockOffAndSaysWhy(failure: DeviceOwnerFailure, notice: AccountNotice) async {
        let lock = FakeAppLockRepository()
        let model = make(lock: lock, owner: FakeDeviceOwner(result: .failure(failure)))
        model.load()
        await model.setLock(enabled: true, reason: "r")
        #expect(lock.writes.isEmpty)
        #expect(model.setting?.isEnabled == false)
        #expect(model.lockNotice == notice)
    }

    @Test func aChoiceThatCannotBeSavedLeavesTheSettingAsItWasAndSaysSo() async {
        let lock = FakeAppLockRepository()
        lock.failWrites()
        let model = make(lock: lock)
        model.load()
        await model.setLock(enabled: true, reason: "r")
        #expect(model.setting?.isEnabled == false)
        #expect(model.lockNotice == .lockSaveFailed)
    }

    @Test func onlyALockThatChangedIsTold() async {
        let lock = FakeAppLockRepository()
        let model = make(lock: lock)
        var told = 0
        model.onLockChanged = { told += 1 }
        model.load()
        lock.failWrites()
        await model.setLock(enabled: true, reason: "r")
        #expect(told == 0)
        lock.failWrites(false)
        await model.setLock(enabled: true, reason: "r")
        #expect(told == 1)
    }

    @Test func turningOffNeedsNoCheck() async {
        let lock = FakeAppLockRepository(enabled: true)
        let owner = FakeDeviceOwner(result: .failure(.failed))
        let model = make(lock: lock, owner: owner)
        model.load()
        await model.setLock(enabled: false, reason: "r")
        #expect(owner.reasons.isEmpty)
        #expect(!lock.enabled)
        #expect(model.setting?.isEnabled == false)
    }

    @Test func aNewTryClearsTheOldMessage() async {
        let lock = FakeAppLockRepository()
        lock.failWrites()
        let model = make(lock: lock)
        model.load()
        await model.setLock(enabled: true, reason: "r")
        lock.failWrites(false)
        await model.setLock(enabled: true, reason: "r")
        #expect(model.lockNotice == nil)
        #expect(model.setting?.isEnabled == true)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSecondChangeWhileOneIsRunningDoesNothing() async {
        let gate = AsyncGate()
        let owner = GatedDeviceOwner(gate: gate)
        let model = make(owner: owner)
        model.load()
        let first = Task { await model.setLock(enabled: true, reason: "r") }
        await waitUntil { model.isChangingLock }
        // Run it apart and give it a moment: without the guard it would prompt a second time.
        let second = Task { await model.setLock(enabled: true, reason: "r") }
        try? await Task.sleep(for: .milliseconds(100))
        await gate.open()
        await first.value
        await second.value
        #expect(owner.prompts == 1)
        #expect(!model.isChangingLock)
    }

    // MARK: Logging out

    @Test func loggingOutTellsTheServerClearsTheDeviceAndLeaves() async {
        let auth = FakeAuthRepository()
        var left = 0
        let model = make(auth: auth) { left += 1 }
        await model.logOut()
        #expect(auth.calls == ["revokeSession", "clearSession"])
        #expect(left == 1)
        #expect(model.logoutNotice == nil)
    }

    @Test func anUnreachableServerStillLogsThePersonOut() async {
        var left = 0
        let model = make(auth: FakeAuthRepository(.init(revoke: .failure(AppError.offline)))) { left += 1 }
        await model.logOut()
        #expect(left == 1)
    }

    @Test func aDeviceThatCannotClearTheSessionStaysAndSaysSo() async {
        var left = 0
        let auth = FakeAuthRepository(.init(clear: .failure(FakeStorageFailure())))
        let model = make(auth: auth) { left += 1 }
        await model.logOut()
        #expect(left == 0)
        #expect(model.logoutNotice == .logoutFailed)
        #expect(!model.isLoggingOut)
    }

    @Test(.timeLimit(.minutes(1)))
    func aSecondLogoutWhileOneIsRunningDoesNothing() async {
        let gate = AsyncGate()
        let auth = FakeAuthRepository(revokeGate: gate)
        var left = 0
        let model = make(auth: auth) { left += 1 }
        let first = Task { await model.logOut() }
        await waitUntil { model.isLoggingOut }
        // Run it apart and give it a moment: without the guard it would log out a second time.
        let second = Task { await model.logOut() }
        try? await Task.sleep(for: .milliseconds(100))
        await gate.open()
        await first.value
        await second.value
        #expect(auth.calls == ["revokeSession", "clearSession"])
        #expect(left == 1)
    }

    // MARK: Words

    @Test func everyNoticeHasItsOwnKey() {
        let keys = AccountNotice.allCases.map(\.key)
        #expect(Set(keys).count == keys.count)
        #expect(Set(keys) == Set(AccountNotice.allKeys))
    }
}
