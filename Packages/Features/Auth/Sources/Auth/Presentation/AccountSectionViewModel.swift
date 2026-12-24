import Observation

/// State for the account section of Settings: the app lock switch and Log out. It holds no
/// rules: the use cases decide, and this shows what they said.
@MainActor
@Observable
final class AccountSectionViewModel {
    /// `nil` until read, or when it could not be read. The switch is not shown then, because
    /// showing "off" for a lock that may be on would mislead.
    private(set) var setting: AppLockSetting?
    private(set) var lockNotice: AccountNotice?
    private(set) var logoutNotice: AccountNotice?
    private(set) var isChangingLock = false
    private(set) var isLoggingOut = false

    var onLockChanged: (() -> Void)?

    private let loadSetting: LoadAppLockSettingUseCase
    private let setLockUseCase: SetAppLockUseCase
    private let logout: LogoutUseCase
    private let onLoggedOut: @MainActor () -> Void

    init(
        loadSetting: LoadAppLockSettingUseCase,
        setLock: SetAppLockUseCase,
        logout: LogoutUseCase,
        onLoggedOut: @escaping @MainActor () -> Void
    ) {
        self.loadSetting = loadSetting
        setLockUseCase = setLock
        self.logout = logout
        self.onLoggedOut = onLoggedOut
    }

    /// Whether the switch can be touched: turning the lock off always works, turning it on needs
    /// a device that can check its owner.
    var canChangeLock: Bool {
        guard let setting, !isChangingLock else { return false }
        return setting.isEnabled || setting.canEnable
    }

    /// The message under the switch: what just went wrong, or else why the switch is off.
    var shownLockNotice: AccountNotice? {
        if let lockNotice { return lockNotice }
        guard let setting, !setting.isEnabled else { return nil }
        switch setting.availability {
        case .available: return nil
        case .noPasscode: return .noPasscode
        case .unavailable: return .ownerUnavailable
        }
    }

    /// Reads the saved choice and what the device can do. Called whenever the section appears,
    /// so a passcode added or removed in the Settings app shows up.
    func load() {
        switch loadSetting.execute() {
        case let .success(setting):
            self.setting = setting
            lockNotice = nil
        case .failure:
            setting = nil
            lockNotice = .lockUnreadable
        }
    }

    /// Turns the lock on or off. A second call while one is running does nothing.
    /// - Parameter reason: the text under the Face ID prompt, already translated.
    func setLock(enabled: Bool, reason: String) async {
        guard !isChangingLock, let current = setting else { return }
        isChangingLock = true
        defer { isChangingLock = false }
        lockNotice = nil
        switch await setLockUseCase.execute(enabled: enabled, reason: reason) {
        case let .changed(isEnabled):
            setting = AppLockSetting(isEnabled: isEnabled, availability: current.availability)
            onLockChanged?()
        case let .notChanged(failure):
            lockNotice = Self.notice(for: failure)
            // A passcode may have been removed since the section appeared.
            if failure == .noPasscode || failure == .unavailable { load(keeping: lockNotice) }
        case .failed:
            lockNotice = .lockSaveFailed
        }
    }

    /// Ends the session. A second call while one is running does nothing.
    func logOut() async {
        guard !isLoggingOut else { return }
        isLoggingOut = true
        defer { isLoggingOut = false }
        logoutNotice = nil
        do {
            switch try await logout.execute() {
            case .loggedOut: onLoggedOut()
            case .failed: logoutNotice = .logoutFailed
            }
        } catch {
            // Cancelled: the screen went away, so there is nothing to show.
            return
        }
    }

    private func load(keeping notice: AccountNotice?) {
        load()
        if lockNotice == nil { lockNotice = notice }
    }

    private static func notice(for failure: DeviceOwnerFailure) -> AccountNotice? {
        switch failure {
        case .cancelled: nil
        case .failed: .ownerCheckFailed
        case .noPasscode: .noPasscode
        case .unavailable: .ownerUnavailable
        }
    }
}
