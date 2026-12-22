import Auth
import Transfers

extension OwnerCheckResult {
    /// The one place where the device check from Auth becomes what Transfers understands. Only a
    /// passed check lets money move; every other answer keeps it where it is.
    init(_ check: DeviceOwnerCheck) {
        switch check {
        case .passed: self = .passed
        case .cancelled: self = .cancelled
        case .failed: self = .failed
        case .unavailable: self = .unavailable
        }
    }
}
