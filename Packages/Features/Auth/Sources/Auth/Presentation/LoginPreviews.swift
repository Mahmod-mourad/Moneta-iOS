#if DEBUG
    import Core
    import DesignSystem
    import SwiftUI

    /// A repository for previews only: sign-in always fails with a wrong password, so the error
    /// state can be seen without a server.
    private struct PreviewRepository: AuthRepository {
        func hasSession() async throws -> Bool { false }
        func signIn(_: Credentials) async throws -> UserProfile { throw AppError.unauthorized }
        func loadProfile() async throws -> UserProfile { throw AppError.unknown }
        func savedProfile() async -> UserProfile? { nil }
        func clearSession() async throws -> EndedSession { EndedSession {} }
        func deleteAccount(password _: String) async throws {}
        func sessionExpirations() -> AsyncStream<Void> { AsyncStream { $0.finish() } }
    }

    @MainActor
    private func previewModel(failing: Bool) -> LoginViewModel {
        let model = LoginViewModel(login: LoginUseCase(repository: PreviewRepository())) { _ in }
        model.email = "layla@moneta.test"
        if failing { model.password = "wrong-pass" }
        return model
    }

    private struct FailingLogin: View {
        @State private var model = previewModel(failing: true)

        var body: some View {
            LoginView(viewModel: model, showsSessionEnded: false)
                .task { await model.submit() }
        }
    }

    #Preview("Login: EN light") {
        LoginView(viewModel: previewModel(failing: false), showsSessionEnded: false).dsPreview(.englishLight)
    }

    #Preview("Login: AR dark, session ended") {
        LoginView(viewModel: previewModel(failing: false), showsSessionEnded: true).dsPreview(.arabicDark)
    }

    #Preview("Login: EN large text, wrong password") {
        FailingLogin().dsPreview(.englishLargeText)
    }

    #Preview("Login: AR light, wrong password") {
        FailingLogin().dsPreview(.arabicLight)
    }
#endif
