@testable import Auth
import Core
import Foundation
import Testing

struct LogoutUseCaseTests {
    @Test func tellsTheServerThenClearsThisDevice() async throws {
        let repository = FakeAuthRepository()
        let result = try await LogoutUseCase(repository: repository).execute()
        #expect(result == .loggedOut(serverRevoked: true))
        #expect(repository.calls == ["revokeSession", "clearSession"])
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .sessionExpired])
    func anUnreachableServerDoesNotStopThePersonFromLoggingOut(error: AppError) async throws {
        let repository = FakeAuthRepository(.init(revoke: .failure(error)))
        let result = try await LogoutUseCase(repository: repository).execute()
        #expect(result == .loggedOut(serverRevoked: false))
        #expect(repository.calls == ["revokeSession", "clearSession"])
    }

    @Test func aCancelledServerCallStillClearsThisDevice() async throws {
        let repository = FakeAuthRepository(.init(revoke: .failure(CancellationError())))
        let result = try await LogoutUseCase(repository: repository).execute()
        #expect(result == .loggedOut(serverRevoked: false))
        #expect(repository.calls == ["revokeSession", "clearSession"])
    }

    @Test func aFailureToClearThisDeviceIsReported() async throws {
        let repository = FakeAuthRepository(.init(clear: .failure(FakeStorageFailure())))
        let result = try await LogoutUseCase(repository: repository).execute()
        #expect(result == .failed(.unknown))
    }
}
