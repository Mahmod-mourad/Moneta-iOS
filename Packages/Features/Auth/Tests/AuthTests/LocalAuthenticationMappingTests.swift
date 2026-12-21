@testable import Auth
import LocalAuthentication
import Testing

struct LocalAuthenticationMappingTests {
    @Test(arguments: [
        (code: LAError.Code.userCancel, failure: DeviceOwnerFailure.cancelled),
        (code: .appCancel, failure: .cancelled),
        (code: .systemCancel, failure: .cancelled),
        (code: .authenticationFailed, failure: .failed),
        (code: .biometryLockout, failure: .failed),
        (code: .userFallback, failure: .failed),
        (code: .passcodeNotSet, failure: .noPasscode),
        (code: .biometryNotAvailable, failure: .unavailable),
        (code: .biometryNotEnrolled, failure: .unavailable),
        (code: .notInteractive, failure: .unavailable),
        (code: .invalidContext, failure: .unavailable)
    ])
    func mapsEachSystemErrorToAFailureTheAppUnderstands(code: LAError.Code, failure: DeviceOwnerFailure) {
        #expect(LocalAuthenticationMapping.failure(for: code.rawValue) == failure)
    }

    @Test func anUnknownCodeIsUnavailableSoTheAppStaysLocked() {
        #expect(LocalAuthenticationMapping.failure(for: 987_654) == .unavailable)
        #expect(LocalAuthenticationMapping.failure(for: nil) == .unavailable)
    }

    @Test func availabilityFromTheReasonTheCheckCouldNotRun() {
        #expect(LocalAuthenticationMapping
            .availability(forErrorCode: LAError.Code.passcodeNotSet.rawValue) == .noPasscode)
        #expect(LocalAuthenticationMapping
            .availability(forErrorCode: LAError.Code.biometryNotAvailable.rawValue) == .unavailable)
        #expect(LocalAuthenticationMapping.availability(forErrorCode: nil) == .unavailable)
    }

    @Test(arguments: [
        (type: LABiometryType.none, kind: BiometryKind.passcodeOnly),
        (type: .faceID, kind: .faceID),
        (type: .touchID, kind: .touchID),
        (type: .opticID, kind: .opticID)
    ])
    func mapsTheBiometryType(type: LABiometryType, kind: BiometryKind) {
        #expect(LocalAuthenticationMapping.kind(for: type) == kind)
    }
}
