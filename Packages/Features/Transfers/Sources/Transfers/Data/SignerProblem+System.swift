import Foundation
import LocalAuthentication
import Security

/// What the system says, in the words of this feature.
extension SignerProblem {
    /// The system could not check the owner, or the owner did not pass.
    init(ownerCheck error: (any Error)?) {
        if let known = error as? SignerProblem {
            self = known
            return
        }
        self = switch (error as? LAError)?.code {
        case .userCancel, .systemCancel, .appCancel, .userFallback: .cancelled
        case .authenticationFailed: .notRecognised
        case .biometryLockout: .lockedOut
        case .biometryNotEnrolled, .passcodeNotSet: .notEnrolled
        // No sensor, or the person did not allow Face ID for this app.
        case .biometryNotAvailable: .noHardware
        default: .failed
        }
    }

    /// There is no signature although the owner passed a moment ago. When the key still says no, it was made for other
    /// faces. An app that left the screen meanwhile is no reason to throw a good key away.
    init(signing error: CFError?) {
        guard let error else {
            self = .failed
            return
        }
        // A CFError never casts to LAError by itself, so it is built again.
        let known = NSError(domain: CFErrorGetDomain(error) as String, code: CFErrorGetCode(error))
        if let owner = known as Error as? LAError, owner.code != .authenticationFailed {
            self.init(ownerCheck: owner)
            return
        }
        let isAway = known.domain == NSOSStatusErrorDomain && known.code == Int(errSecInteractionNotAllowed)
        self = isAway ? .failed : .keyInvalidated
    }
}
