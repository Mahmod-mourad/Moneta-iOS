@testable import Auth
import Core
import Foundation
import Testing

struct RestoreSessionUseCaseTests {
    @Test func noSavedSessionMeansSignedOutAndNothingIsLoaded() async throws {
        let repository = FakeAuthRepository(.init(hasSession: .success(false)))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .resolved(.restored(nil)))
        #expect(repository.calls == ["hasSession"])
    }

    @Test func aSavedSessionLoadsTheProfile() async throws {
        let repository = FakeAuthRepository()
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .resolved(.restored(Fixtures.layla)))
        #expect(repository.calls == ["hasSession", "loadProfile"])
    }

    @Test func aSavedProfileOpensTheAppWithoutAskingTheServer() async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.offline), saved: Fixtures.layla))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .opened(Fixtures.layla))
        #expect(repository.calls == ["hasSession"])
    }

    @Test func aSavedProfileOpensNothingWithoutASession() async throws {
        let repository = FakeAuthRepository(.init(hasSession: .success(false), saved: Fixtures.layla))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .resolved(.restored(nil)))
    }

    /// They were promised that nothing of theirs stays here. So the server has to say first that they are still known.
    @Test(arguments: [LeaveRequest.logOut, .deleteAccount])
    func someoneWhoAskedToLeaveIsNotLetInWithoutTheServer(request: LeaveRequest) async throws {
        let notes = KeychainLeaveNoteRepository(keychain: InMemoryKeychain())
        try notes.save(request)
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.offline), saved: Fixtures.layla))
        let leave = LeaveUseCase(notes: notes, lock: FakeAppLockRepository())
        #expect(try await RestoreSessionUseCase(repository: repository, leave: leave).execute() == .failed(.offline))
        #expect(try notes.request() == request)
    }

    @Test func aNoteThatCannotBeReadCountsAsARequestToLeave() async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.offline), saved: Fixtures.layla))
        let leave = LeaveUseCase(
            notes: KeychainLeaveNoteRepository(keychain: FailingKeychain()), lock: FakeAppLockRepository()
        )
        #expect(try await RestoreSessionUseCase(repository: repository, leave: leave).execute() == .failed(.offline))
    }

    @Test func aSessionThatCannotBeRenewedIsExpiredAndNeedsNoExtraCleanup() async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(AppError.sessionExpired)))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .resolved(.expired))
        #expect(!repository.calls.contains("clearSession"))
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .rateLimited])
    func networkTroubleKeepsTheSessionAndAsksForARetry(error: AppError) async throws {
        let repository = FakeAuthRepository(.init(profile: .failure(error)))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .failed(error))
        #expect(!repository.calls.contains("clearSession"))
    }

    @Test func aStorageErrorStopsBeforeLoadingAnything() async throws {
        let repository = FakeAuthRepository(.init(hasSession: .failure(FakeStorageFailure())))
        let result = try await RestoreSessionUseCase(repository: repository).execute()
        #expect(result == .failed(.unknown))
        #expect(repository.calls == ["hasSession"])
    }

    @Test func cancellationIsPassedOn() async {
        let repository = FakeAuthRepository(.init(profile: .failure(CancellationError())))
        await #expect(throws: CancellationError.self) {
            try await RestoreSessionUseCase(repository: repository).execute()
        }
    }
}
