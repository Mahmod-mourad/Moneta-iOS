import Core

/// Reads what the Settings toggle needs.
struct LoadAppLockSettingUseCase {
    let repository: any AppLockRepository
    let authenticator: any DeviceOwnerAuthenticating

    /// A setting that cannot be read is an error, not "off": showing the lock as off when it may be on would mislead.
    func execute() -> Result<AppLockSetting, AppError> {
        do {
            let enabled = try repository.isEnabled()
            return .success(AppLockSetting(isEnabled: enabled, availability: authenticator.availability()))
        } catch {
            return .failure(error as? AppError ?? .unknown)
        }
    }
}
