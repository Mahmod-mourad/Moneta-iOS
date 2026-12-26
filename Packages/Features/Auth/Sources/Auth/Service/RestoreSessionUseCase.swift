import Core

/// How the check at launch ended.
enum RestoreResult: Equatable, Sendable {
    /// The question is answered: signed in, nothing saved, or the saved session had ended.
    case resolved(SessionChange)
    /// A session and a profile are saved, so the person is let in. The server has not been asked yet.
    case opened(UserProfile)
    /// The check could not finish, for example offline. The saved session is kept, so asking again can work.
    case failed(AppError)
}

/// At launch, finds out whether the person is still signed in.
///
/// With a saved profile it does not wait for the server, so the app opens on a train too (ADR 035). Someone who asked to
/// leave is the exception: they were promised that nothing of theirs stays, so the server has to know them first.
struct RestoreSessionUseCase {
    let repository: any AuthRepository
    let leave: LeaveUseCase

    /// - Throws: only `CancellationError`.
    func execute() async throws -> RestoreResult {
        do {
            guard try await repository.hasSession() else { return .resolved(.restored(nil)) }
            if !leave.isUnfinished(), let profile = await repository.savedProfile() { return .opened(profile) }
            return try await .resolved(.restored(repository.loadProfile()))
        } catch {
            let failure = try appError(from: error)
            // The session store already removed the tokens when the server refused to renew them.
            return failure == .sessionExpired ? .resolved(.expired) : .failed(failure)
        }
    }
}
