import LocalAuthentication

/// Turns LocalAuthentication's answers into the app's own types. Pure, so it can be tested
/// without a screen or an enrolled face.
enum LocalAuthenticationMapping {
    /// Anything unknown is "unavailable", which keeps the app locked.
    static func failure(for code: Int?) -> DeviceOwnerFailure {
        guard let code, let known = LAError.Code(rawValue: code) else { return .unavailable }
        switch known {
        case .userCancel, .appCancel, .systemCancel: return .cancelled
        case .authenticationFailed, .biometryLockout, .userFallback: return .failed
        case .passcodeNotSet: return .noPasscode
        default: return .unavailable
        }
    }

    /// Why the system said it could not run the check.
    static func availability(forErrorCode code: Int?) -> DeviceOwnerAvailability {
        code == LAError.Code.passcodeNotSet.rawValue ? .noPasscode : .unavailable
    }

    static func kind(for type: LABiometryType) -> BiometryKind {
        switch type {
        case .faceID: .faceID
        case .touchID: .touchID
        case .opticID: .opticID
        case .none: .passcodeOnly
        @unknown default: .passcodeOnly
        }
    }
}
