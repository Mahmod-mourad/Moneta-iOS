/// What the device can use to check that its owner is present.
enum BiometryKind: Equatable, Sendable {
    /// No biometrics: only the device passcode.
    case passcodeOnly
    case faceID
    case touchID
    case opticID
}

/// Whether the device can check its owner right now.
enum DeviceOwnerAvailability: Equatable, Sendable {
    case available(BiometryKind)
    /// The device has no passcode, so nothing protects it and nothing can be checked.
    case noPasscode
    /// Some other reason the check cannot run.
    case unavailable
}

/// Why a check of the device owner did not pass.
enum DeviceOwnerFailure: Equatable, Sendable {
    /// The person closed the prompt.
    case cancelled
    /// The face, finger or passcode was wrong, or the system gave up after too many tries.
    case failed
    case noPasscode
    case unavailable
}

/// The answer from a check of the device owner.
enum DeviceOwnerResult: Equatable, Sendable {
    case success
    case failure(DeviceOwnerFailure)
}
