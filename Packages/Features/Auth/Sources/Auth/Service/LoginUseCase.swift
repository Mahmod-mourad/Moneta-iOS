import Core

/// How a sign-in attempt ended.
enum LoginResult: Equatable, Sendable {
    case signedIn(UserProfile)
    /// The email or password broke a rule, so nothing was sent.
    case invalid(CredentialsError)
    /// The server or the network said no. `.unauthorized` means wrong email or password.
    case failed(AppError)
}

/// Checks the input, then signs the person in.
struct LoginUseCase {
    let repository: any AuthRepository

    /// - Throws: only `CancellationError`.
    func execute(email: String, password: String) async throws -> LoginResult {
        let credentials: Credentials
        do {
            credentials = try Credentials(email: email, password: password)
        } catch {
            return .invalid(error)
        }
        do {
            return try await .signedIn(repository.signIn(credentials))
        } catch {
            return try .failed(appError(from: error))
        }
    }
}
