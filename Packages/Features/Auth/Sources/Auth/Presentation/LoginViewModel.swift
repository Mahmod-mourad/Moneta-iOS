import Core
import Observation

/// State for the sign-in screen. It holds no rules: it calls one use case and shows the result.
@MainActor
@Observable
final class LoginViewModel {
    var email = "" {
        didSet { clearErrors() }
    }

    var password = "" {
        didSet { clearErrors() }
    }

    private(set) var isSubmitting = false
    /// An email or password rule that was broken. Nothing was sent.
    private(set) var fieldError: CredentialsError?
    /// What went wrong with the request itself.
    private(set) var failure: AppError?

    private let login: LoginUseCase
    private let onSignedIn: @MainActor (UserProfile) -> Void

    init(login: LoginUseCase, onSignedIn: @escaping @MainActor (UserProfile) -> Void) {
        self.login = login
        self.onSignedIn = onSignedIn
    }

    var canSubmit: Bool {
        !isSubmitting
            && !email.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            && !password.isEmpty
    }

    /// Signs in. A second call while one is running does nothing.
    func submit() async {
        guard canSubmit else { return }
        isSubmitting = true
        defer { isSubmitting = false }
        fieldError = nil
        failure = nil
        do {
            switch try await login.execute(email: email, password: password) {
            case let .signedIn(profile):
                password = ""
                onSignedIn(profile)
            case let .invalid(error):
                fieldError = error
            case let .failed(error):
                // A wrong password is worth retyping. A network error is not the person's fault,
                // so what they typed stays. The password is cleared first: changing it clears the
                // errors, so the failure has to be set after.
                if error == .unauthorized { password = "" }
                failure = error
            }
        } catch is CancellationError {
            return
        } catch {
            failure = .unknown
        }
    }

    /// Forgets everything typed, for the screen that follows a log out.
    func reset() {
        email = ""
        password = ""
    }

    private func clearErrors() {
        fieldError = nil
        failure = nil
    }
}
