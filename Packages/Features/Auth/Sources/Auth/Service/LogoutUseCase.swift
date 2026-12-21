import Core

/// How logging out ended.
enum LogoutResult: Equatable, Sendable {
    /// This device no longer has the session. `serverRevoked` is false when the server could not be reached.
    case loggedOut(serverRevoked: Bool)
    /// The session could not be removed from this device.
    case failed(AppError)
}

/// Ends the session. An unreachable server never keeps a person signed in.
struct LogoutUseCase {
    let repository: any AuthRepository

    /// - Throws: only `CancellationError`.
    func execute() async throws -> LogoutResult {
        let serverRevoked: Bool
        do {
            try await repository.revokeSession()
            serverRevoked = true
        } catch {
            // The server may be offline. The session still ends here, and the result says so.
            serverRevoked = false
        }
        do {
            try await repository.clearSession()
            return .loggedOut(serverRevoked: serverRevoked)
        } catch {
            return try .failed(appError(from: error))
        }
    }
}
