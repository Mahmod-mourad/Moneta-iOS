@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

struct DeleteAccountUseCaseTests {
    private func run(
        _ script: FakeAuthRepository.Script, lock: FakeAppLockRepository = FakeAppLockRepository(enabled: true)
    ) async throws -> (DeleteAccountResult, [String]) {
        let repository = FakeAuthRepository(script)
        let result = try await DeleteAccountUseCase(repository: repository, lock: lock, leave: .fake())
            .execute(password: "secret")
        return (result, repository.calls)
    }

    @Test func deletesOnTheServerFirstThenOnThisDevice() async throws {
        let lock = FakeAppLockRepository(enabled: true)
        let (result, calls) = try await run(.init(), lock: lock)
        #expect(result == .deleted)
        #expect(calls == ["deleteAccount", "clearSession"])
        #expect(!lock.enabled)
    }

    @Test(arguments: [DeletionRefusal.wrongPassword, .transferPending])
    func aRefusalChangesNothingHere(refusal: DeletionRefusal) async throws {
        let lock = FakeAppLockRepository(enabled: true)
        let (result, calls) = try await run(.init(delete: .failure(refusal)), lock: lock)
        #expect(result == .refused(refusal))
        #expect(calls == ["deleteAccount"])
        #expect(lock.enabled)
    }

    @Test(arguments: [AppError.offline, .timeout, .serverUnavailable, .rateLimited])
    func aFailureNeverClaimsTheAccountIsGone(error: AppError) async throws {
        let (result, calls) = try await run(.init(delete: .failure(error)))
        #expect(result == .failed(error))
        #expect(calls == ["deleteAccount"])
    }

    /// The answer to a first request may be lost. The second one then finds no session any more.
    @Test func aSessionThatIsGoneStillClearsThisDevice() async throws {
        let (result, calls) = try await run(.init(delete: .failure(AppError.sessionExpired)))
        #expect(result == .sessionEnded)
        #expect(calls == ["deleteAccount", "clearSession"])
    }

    @Test func aKeychainThatCannotBeClearedDoesNotHideThatTheAccountIsGone() async throws {
        let lock = FakeAppLockRepository(enabled: true)
        lock.failWrites()
        let (result, _) = try await run(.init(clear: .failure(FakeStorageFailure())), lock: lock)
        #expect(result == .deleted)
    }

    /// The next person must not get the lock of the last one.
    @Test func theLockIsTurnedOffEvenWhenTheSessionCannotBeCleared() async throws {
        let lock = FakeAppLockRepository(enabled: true)
        _ = try await run(.init(clear: .failure(FakeStorageFailure())), lock: lock)
        #expect(!lock.enabled)
    }
}

struct RemoteDeleteAccountTests {
    private let current = TokenPair(accessToken: "access-1", refreshToken: "refresh-1")

    @Test func sendsThePasswordWithTheSession() async throws {
        let rig = try RepositoryRig(saved: current)
        try await rig.repository.deleteAccount(password: "secret")
        let request = try #require(rig.bank.requests(to: "/me").first)
        #expect(request.httpMethod == "DELETE")
        #expect(request.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
        #expect(try request.jsonStrings == ["password": "secret"])
    }

    @Test func aWrongPasswordIsNotAnEndedSession() async throws {
        let rig = try RepositoryRig(.init(deleteStatus: 403), saved: current)
        await #expect(throws: DeletionRefusal.wrongPassword) { try await rig.repository.deleteAccount(password: "x") }
        #expect(try rig.storedPair == current)
    }

    @Test func aPendingTransferIsNamed() async throws {
        let rig = try RepositoryRig(.init(deleteStatus: 409, deleteCode: "transfer_pending"), saved: current)
        await #expect(throws: DeletionRefusal.transferPending) { try await rig.repository.deleteAccount(password: "x") }
    }

    @Test func anotherConflictIsNotGuessedAt() async throws {
        let rig = try RepositoryRig(.init(deleteStatus: 409, deleteCode: "something_new"), saved: current)
        await #expect(throws: AppError.unknown) { try await rig.repository.deleteAccount(password: "x") }
    }

    @Test func thePasswordIsNeverPrinted() {
        let endpoint = AuthEndpoints.deleteAccount(password: "secret-word")
        #expect(!String(describing: endpoint).contains("secret-word"))
    }
}

@MainActor
struct DeleteAccountViewModelTests {
    private func make(
        _ script: FakeAuthRepository.Script = .init(), onGone: @escaping @MainActor (Bool) -> Void = { _ in }
    ) -> DeleteAccountViewModel {
        let useCase = DeleteAccountUseCase(
            repository: FakeAuthRepository(script), lock: FakeAppLockRepository(), leave: .fake()
        )
        return DeleteAccountViewModel(delete: useCase, onGone: onGone)
    }

    @Test func nothingCanBeSentWithoutAPassword() async {
        var gone = 0
        let model = make { _ in gone += 1 }
        #expect(!model.canSubmit)
        await model.submit()
        #expect(gone == 0)
    }

    @Test(arguments: [true, false])
    func theAppIsToldWhetherTheServerConfirmed(confirmed: Bool) async {
        var answers: [Bool] = []
        let script = FakeAuthRepository.Script(delete: confirmed ? .success(()) : .failure(AppError.sessionExpired))
        let model = make(script) { answers.append($0) }
        model.password = "secret"
        await model.submit()
        #expect(answers == [confirmed])
        #expect(model.password.isEmpty)
    }

    @Test func aWrongPasswordIsClearedAndExplained() async {
        let model = make(.init(delete: .failure(DeletionRefusal.wrongPassword)))
        model.password = "guess"
        await model.submit()
        #expect(model.notice == .wrongPassword)
        #expect(model.password.isEmpty)
        model.password = "a"
        #expect(model.notice == nil)
    }

    @Test func offlineKeepsThePasswordAndSaysNothingWasConfirmed() async {
        let model = make(.init(delete: .failure(AppError.offline)))
        model.password = "secret"
        await model.submit()
        #expect(model.notice == .notConfirmed)
        #expect(model.password == "secret")
    }

    @Test func closingTheSheetForgetsThePassword() {
        let model = make()
        model.password = "secret"
        model.reset()
        #expect(model.password.isEmpty)
    }

    @Test(arguments: ["en", "ar", "de"])
    func everyTextExists(language: String) throws {
        let path = try #require(Bundle.module.path(forResource: language, ofType: "lproj"))
        let url = URL(fileURLWithPath: path).appendingPathComponent("Localizable.strings")
        let table = try #require(NSDictionary(contentsOf: url) as? [String: String])
        for key in DeletionNotice.allCases.map(\.key) + DeleteAccountView.keys {
            #expect(table[key]?.isEmpty == false, "\(key)")
        }
    }
}
