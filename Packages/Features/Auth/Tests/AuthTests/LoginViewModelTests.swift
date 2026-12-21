@testable import Auth
import Core
import Foundation
import Testing

@MainActor
struct LoginViewModelTests {
    private final class Recorder {
        var profiles: [UserProfile] = []
    }

    private func make(
        _ repository: FakeAuthRepository = FakeAuthRepository()
    ) -> (LoginViewModel, Recorder) {
        let recorder = Recorder()
        let model = LoginViewModel(login: LoginUseCase(repository: repository)) { recorder.profiles.append($0) }
        return (model, recorder)
    }

    private func fill(
        _ model: LoginViewModel,
        email: String = "demo@moneta.test",
        password: String = "moneta-demo-pass"
    ) {
        model.email = email
        model.password = password
    }

    // MARK: Submit button

    @Test func cannotSubmitWithAnEmptyField() {
        let (model, _) = make()
        #expect(!model.canSubmit)
        fill(model, email: "", password: "x")
        #expect(!model.canSubmit)
        fill(model, email: "   ", password: "x")
        #expect(!model.canSubmit)
        fill(model, email: "a@b.co", password: "")
        #expect(!model.canSubmit)
        fill(model)
        #expect(model.canSubmit)
    }

    // MARK: Success

    @Test func aSuccessfulSignInReportsTheProfileAndClearsThePassword() async {
        let (model, recorder) = make()
        fill(model)
        await model.submit()
        #expect(recorder.profiles == [Fixtures.layla])
        #expect(model.password.isEmpty)
        #expect(model.email == "demo@moneta.test")
        #expect(!model.isSubmitting)
        #expect(model.failure == nil)
    }

    // MARK: Input errors

    @Test(arguments: [
        (email: "nope", password: "x", error: CredentialsError.invalidEmail),
        (email: "a@b.co", password: String(repeating: "p", count: 129), error: .passwordTooLong)
    ])
    func badInputShowsAFieldErrorAndSendsNothing(email: String, password: String, error: CredentialsError) async {
        let repository = FakeAuthRepository()
        let (model, recorder) = make(repository)
        fill(model, email: email, password: password)
        await model.submit()
        #expect(model.fieldError == error)
        #expect(repository.calls.isEmpty)
        #expect(recorder.profiles.isEmpty)
        #expect(!model.isSubmitting)
    }

    @Test func editingAFieldClearsTheErrors() async {
        let (model, _) = make()
        fill(model, email: "nope")
        await model.submit()
        #expect(model.fieldError != nil)
        model.email = "nope@moneta.test"
        #expect(model.fieldError == nil)
    }

    // MARK: Server and network errors

    @Test func wrongCredentialsShowTheErrorAndClearOnlyThePassword() async {
        let (model, recorder) = make(FakeAuthRepository(.init(signIn: .failure(AppError.unauthorized))))
        fill(model)
        await model.submit()
        #expect(model.failure == .unauthorized)
        #expect(model.password.isEmpty)
        #expect(model.email == "demo@moneta.test")
        #expect(recorder.profiles.isEmpty)
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .rateLimited, .unknown])
    func aNetworkOrServerErrorKeepsWhatThePersonTyped(error: AppError) async {
        let (model, _) = make(FakeAuthRepository(.init(signIn: .failure(error))))
        fill(model)
        await model.submit()
        #expect(model.failure == error)
        #expect(model.password == "moneta-demo-pass")
    }

    @Test func editingAFieldClearsTheServerError() async {
        let (model, _) = make(FakeAuthRepository(.init(signIn: .failure(AppError.offline))))
        fill(model)
        await model.submit()
        model.password = "other"
        #expect(model.failure == nil)
    }

    // MARK: Double submit and cancellation

    @Test(.timeLimit(.minutes(1)))
    func aSecondTapWhileSigningInSendsNothing() async {
        let gate = AsyncGate()
        let repository = FakeAuthRepository(signInGate: gate)
        let (model, recorder) = make(repository)
        fill(model)
        let first = Task { await model.submit() }
        await waitUntil { model.isSubmitting }
        var secondReturned = false
        let second = Task {
            await model.submit()
            secondReturned = true
        }
        // The second tap must come back at once, while the first is still waiting for the server.
        await waitUntil(timeout: .seconds(2)) { secondReturned }
        #expect(secondReturned)
        await gate.open()
        await first.value
        await second.value
        #expect(repository.calls == ["signIn"])
        #expect(recorder.profiles == [Fixtures.layla])
    }

    @Test func aCancelledSignInShowsNothingAndCanBeTriedAgain() async {
        let (model, recorder) = make(FakeAuthRepository(.init(signIn: .failure(CancellationError()))))
        fill(model)
        await model.submit()
        #expect(model.failure == nil)
        #expect(!model.isSubmitting)
        #expect(recorder.profiles.isEmpty)
        #expect(model.canSubmit)
    }

    // MARK: After logging out

    @Test func resetForgetsTheEmailAndPasswordAndAnyMessage() async {
        let (model, _) = make(FakeAuthRepository(.init(signIn: .failure(AppError.unauthorized))))
        fill(model)
        await model.submit()
        #expect(model.failure != nil)
        model.reset()
        #expect(model.email.isEmpty)
        #expect(model.password.isEmpty)
        #expect(model.failure == nil)
        #expect(model.fieldError == nil)
    }
}
