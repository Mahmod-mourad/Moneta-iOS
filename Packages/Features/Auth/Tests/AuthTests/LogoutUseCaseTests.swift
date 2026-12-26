@testable import Auth
import Core
import Foundation
import Testing

@MainActor
struct LogoutUseCaseTests {
    @Test(.timeLimit(.minutes(1))) func clearsThisDeviceAndThenTellsTheServer() async throws {
        let repository = FakeAuthRepository()
        #expect(try await LogoutUseCase(repository: repository, leave: .fake()).execute() == .loggedOut)
        await waitUntil { repository.calls.count == 2 }
        #expect(repository.calls == ["clearSession", "revoke"])
    }

    /// The app may be closed while the server takes its time. Then the person is logged out already.
    @Test func aSlowServerIsNotWaitedFor() async throws {
        let repository = FakeAuthRepository(revokeGate: AsyncGate())
        #expect(try await LogoutUseCase(repository: repository, leave: .fake()).execute() == .loggedOut)
        #expect(repository.calls == ["clearSession"])
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .sessionExpired])
    func anUnreachableServerDoesNotStopThePersonFromLoggingOut(error: AppError) async throws {
        let repository = FakeAuthRepository(.init(revoke: .failure(error)))
        #expect(try await LogoutUseCase(repository: repository, leave: .fake()).execute() == .loggedOut)
    }

    @Test func aFailureToClearThisDeviceIsReportedAndTheServerIsNotTold() async throws {
        let repository = FakeAuthRepository(.init(clear: .failure(FakeStorageFailure())))
        #expect(try await LogoutUseCase(repository: repository, leave: .fake()).execute() == .failed(.unknown))
        #expect(repository.calls == ["clearSession"])
    }
}
