import LocalAuthentication

/// Checks the device owner with Face ID, Touch ID or the device passcode.
///
/// It uses `deviceOwnerAuthentication`, so the passcode is always the fallback. A new
/// `LAContext` is made for every call: one context must not be reused across attempts, and it is
/// not `Sendable`, so it never leaves the call that made it.
struct LocalAuthenticationAuthenticator: DeviceOwnerAuthenticating {
    func availability() -> DeviceOwnerAvailability {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthentication, error: &error) else {
            return LocalAuthenticationMapping.availability(forErrorCode: error?.code)
        }
        return .available(LocalAuthenticationMapping.kind(for: context.biometryType))
    }

    func authenticate(reason: String) async -> DeviceOwnerResult {
        let context = LAContext()
        do {
            let passed = try await context.evaluatePolicy(.deviceOwnerAuthentication, localizedReason: reason)
            return passed ? .success : .failure(.failed)
        } catch {
            return .failure(LocalAuthenticationMapping.failure(for: (error as NSError).code))
        }
    }
}
