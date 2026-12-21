/// What the Settings toggle needs to know about the app lock.
struct AppLockSetting: Equatable, Sendable {
    let isEnabled: Bool
    let availability: DeviceOwnerAvailability

    /// Turning the lock on needs a device that can check its owner. Turning it off always works.
    var canEnable: Bool {
        if case .available = availability { true } else { false }
    }
}
