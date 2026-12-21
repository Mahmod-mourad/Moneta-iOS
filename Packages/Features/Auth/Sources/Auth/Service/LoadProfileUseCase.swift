import Core

/// Loads the profile of the signed-in user.
struct LoadProfileUseCase {
    let repository: any AuthRepository

    /// - Throws: only `CancellationError`.
    func execute() async throws -> Result<UserProfile, AppError> {
        do {
            return try await .success(repository.loadProfile())
        } catch {
            return try .failure(appError(from: error))
        }
    }
}
