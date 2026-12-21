/// How an unlock attempt ended.
enum UnlockResult: Equatable, Sendable {
    case unlocked
    case stayLocked(DeviceOwnerFailure)
}

/// Asks the owner to prove they are there.
struct UnlockAppUseCase {
    let authenticator: any DeviceOwnerAuthenticating

    /// - Parameter reason: The text under the system prompt, already translated.
    func execute(reason: String) async -> UnlockResult {
        switch await authenticator.authenticate(reason: reason) {
        case .success:
            .unlocked
        // No passcode means no lock can exist on this device, so nobody is locked out of it.
        case .failure(.noPasscode):
            .unlocked
        case let .failure(failure):
            .stayLocked(failure)
        }
    }
}
