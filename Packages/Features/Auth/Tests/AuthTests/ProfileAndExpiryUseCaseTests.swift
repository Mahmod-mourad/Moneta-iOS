@testable import Auth
import Core
import Foundation
import Testing

struct ProfileAndExpiryUseCaseTests {
    @Test func loadsTheProfile() async throws {
        let repository = FakeAuthRepository()
        let result = try await LoadProfileUseCase(repository: repository).execute()
        #expect(result == .success(Fixtures.layla))
    }

    @Test(arguments: [AppError.sessionExpired, .offline, .timeout, .serverUnavailable])
    func aFailureComesBackAsAValue(error: AppError) async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(error)))
        #expect(try await LoadProfileUseCase(repository: repository).execute() == .failure(error))
    }

    @Test func anUnexpectedErrorBecomesUnknown() async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(FakeStorageFailure())))
        #expect(try await LoadProfileUseCase(repository: repository).execute() == .failure(.unknown))
    }

    @Test func cancellationIsPassedOn() async {
        let repository = FakeAuthRepository(.init(profile: .failure(CancellationError())))
        await #expect(throws: CancellationError.self) {
            try await LoadProfileUseCase(repository: repository).execute()
        }
    }

    @Test(.timeLimit(.minutes(1)))
    func reportsEachTimeTheServerEndsTheSession() async {
        let repository = FakeAuthRepository()
        var expirations = ObserveSessionExpiryUseCase(repository: repository).execute().makeAsyncIterator()
        repository.expireSession()
        #expect(await expirations.next() != nil)
        repository.expireSession()
        #expect(await expirations.next() != nil)
    }
}
