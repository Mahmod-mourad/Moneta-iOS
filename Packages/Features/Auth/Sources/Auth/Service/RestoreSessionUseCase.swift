import Core

/// How the check at launch ended.
enum RestoreResult: Equatable, Sendable {
    /// The question is answered: signed in, nothing saved, or the saved session had ended.
    case resolved(SessionChange)
    /// The check could not finish, for example offline. The saved session is kept, so asking again can work.
    case failed(AppError)
}

/// At launch, finds out whether the person is still signed in.
struct RestoreSessionUseCase {
    let repository: any AuthRepository

    /// - Throws: only `CancellationError`.
    func execute() async throws -> RestoreResult {
        do {
            guard try await repository.hasSession() else { return .resolved(.restored(nil)) }
            return try await .resolved(.restored(repository.loadProfile()))
        } catch {
            let failure = try appError(from: error)
            // The session store already removed the tokens when the server refused to renew them.
            return failure == .sessionExpired ? .resolved(.expired) : .failed(failure)
        }
    }
}
