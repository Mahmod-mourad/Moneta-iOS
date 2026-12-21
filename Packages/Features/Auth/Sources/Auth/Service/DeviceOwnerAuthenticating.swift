/// Checks that the person holding the device is its owner: Face ID, Touch ID or the passcode.
/// The Data layer implements it with LocalAuthentication.
protocol DeviceOwnerAuthenticating: Sendable {
    func availability() -> DeviceOwnerAvailability

    /// Shows the system prompt. `reason` is the text under the prompt, already translated.
    func authenticate(reason: String) async -> DeviceOwnerResult
}
