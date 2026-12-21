@testable import Auth
import Core
import Foundation
import Testing

struct LoginUseCaseTests {
    @Test func signsInWithTrimmedCredentialsAndReturnsTheProfile() async throws {
        let repository = FakeAuthRepository()
        let result = try await LoginUseCase(repository: repository)
            .execute(email: "  demo@moneta.test ", password: "moneta-demo-pass")
        #expect(result == .signedIn(Fixtures.layla))
        #expect(repository.receivedCredentials?.email == "demo@moneta.test")
        #expect(repository.calls == ["signIn"])
    }

    @Test(arguments: [
        (email: "", password: "x", error: CredentialsError.emptyEmail),
        (email: "nope", password: "x", error: .invalidEmail),
        (email: "a@b.co", password: "", error: .emptyPassword)
    ])
    func badInputIsReportedAndNothingIsSent(email: String, password: String, error: CredentialsError) async throws {
        let repository = FakeAuthRepository()
        let result = try await LoginUseCase(repository: repository).execute(email: email, password: password)
        #expect(result == .invalid(error))
        #expect(repository.calls.isEmpty)
    }

    @Test(arguments: [AppError.unauthorized, .rateLimited, .offline, .timeout, .serverUnavailable])
    func aKnownFailureComesBackAsAValue(error: AppError) async throws {
        let repository = FakeAuthRepository(.init(signIn: .failure(error)))
        let result = try await LoginUseCase(repository: repository).execute(email: "a@b.co", password: "x")
        #expect(result == .failed(error))
    }

    @Test func anUnexpectedErrorBecomesUnknown() async throws {
        let repository = FakeAuthRepository(.init(signIn: .failure(FakeStorageFailure())))
        let result = try await LoginUseCase(repository: repository).execute(email: "a@b.co", password: "x")
        #expect(result == .failed(.unknown))
    }

    @Test func aCancelledSignInIsNotAFailureTheUserSees() async {
        let repository = FakeAuthRepository(.init(signIn: .failure(CancellationError())))
        await #expect(throws: CancellationError.self) {
            try await LoginUseCase(repository: repository).execute(email: "a@b.co", password: "x")
        }
    }
}
