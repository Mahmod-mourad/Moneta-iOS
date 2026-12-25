import Core

/// How logging out ended.
enum LogoutResult: Equatable, Sendable {
    /// This device no longer has the session.
    case loggedOut
    /// The session could not be removed from this device.
    case failed(AppError)
}

/// Ends the session: first on this device, and then the server is told. The other way round, an app that is closed while a
/// slow server answers would still be signed in at the next start, with everything that the person wanted to be gone.
struct LogoutUseCase {
    let repository: any AuthRepository
    let leave: LeaveUseCase

    /// Returns without waiting for the server. An unreachable one never keeps a person signed in, and the session then
    /// ends there when it runs out.
    ///
    /// - Throws: only `CancellationError`.
    func execute() async throws -> LogoutResult {
        leave.begin(.logOut)
        do {
            let ended = try await repository.clearSession()
            // Not part of the caller's task, because the screen that asked goes away.
            Task {
                do { try await ended.revoke() } catch {
                    AppLogger.make(category: "auth").error("The server was not told about a log out")
                }
            }
            return .loggedOut
        } catch {
            leave.forget()
            return try .failed(appError(from: error))
        }
    }
}
