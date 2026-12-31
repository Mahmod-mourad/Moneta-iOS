import Foundation

/// Why the phone gave no signature. Nothing was sent in any of these cases.
public enum SignerProblem: Error, Equatable, Sendable, CaseIterable {
    case cancelled
    case notRecognised
    /// Too many tries. The passcode has to be entered first.
    case lockedOut
    /// No face or finger is set up.
    case notEnrolled
    /// The key is gone, or it was made for the faces and fingers that were enrolled before.
    case keyInvalidated
    /// No Secure Enclave, or the person does not allow Face ID for this app.
    case noHardware
    case failed
}

/// The key of this phone that approves transfers. The private half never leaves the implementation.
public protocol TransferSigner: Sendable {
    /// The key is kept without the Secure Enclave. That happens only in a debug build on the simulator.
    var keepsKeyInSoftware: Bool { get }
    /// The public half as the bank reads it (SPKI, DER), or nil when this phone has no key.
    func publicKey() async throws(SignerProblem) -> Data?
    /// Makes a new key in place of the old one, and returns the public half.
    func makeKey() async throws(SignerProblem) -> Data
    /// Shows Face ID or Touch ID with `reason` under it, and signs `payload` only after it passed.
    func sign(_ payload: Data, reason: String) async throws(SignerProblem) -> Data
    /// Nothing happens when there is no key.
    func deleteKey() throws(SignerProblem)
}
