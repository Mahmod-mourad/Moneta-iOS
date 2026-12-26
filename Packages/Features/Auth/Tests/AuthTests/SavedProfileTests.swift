@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

/// The profile is saved next to the tokens and goes with them. Nobody may ever see the one of the person before.
struct SavedProfileTests {
    private let tokens = TokenPair(accessToken: "access-1", refreshToken: "refresh-1")

    private func savedProfile(in rig: RepositoryRig) throws -> Data? {
        try rig.keychain.data(for: KeychainProfileStore.key)
    }

    // MARK: Saving

    @Test func signingInAndLoadingSaveTheProfile() async throws {
        let rig = try RepositoryRig()
        #expect(await rig.repository.savedProfile() == nil)
        _ = try await rig.repository.signIn(.demo())
        #expect(await rig.repository.savedProfile() == Fixtures.layla)
        rig.bank.update { $0.person = Fixtures.sam }
        let renamed = try await rig.repository.loadProfile()
        #expect(await rig.repository.savedProfile() == renamed)
    }

    @Test func aFailedLoadKeepsTheSavedProfile() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        rig.bank.update { $0.networkError = URLError(.notConnectedToInternet) }
        await #expect(throws: AppError.offline) { try await rig.repository.loadProfile() }
        #expect(await rig.repository.savedProfile() == Fixtures.layla)
    }

    // MARK: Removing

    @Test func loggingOutRemovesIt() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        try await rig.repository.clearSession()
        #expect(try savedProfile(in: rig) == nil)
    }

    @Test func aSessionThatTheServerEndsTakesItAlong() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        rig.bank.update { ($0.meStatus, $0.refreshStatus) = (401, 401) }
        await #expect(throws: AppError.sessionExpired) { try await rig.repository.loadProfile() }
        #expect(try savedProfile(in: rig) == nil)
    }

    /// "Log out failed" has to be true then: the session is still here, and trying again can work.
    @Test func aProfileThatCannotBeRemovedKeepsTheSession() async throws {
        let keychain = InMemoryKeychain()
        try KeychainTokenPersistence(keychain: keychain).save(tokens)
        let persistence = KeychainTokenPersistence(keychain: ProfileIsStuck(storage: keychain))
        #expect(throws: KeychainError.interactionNotAllowed) { try persistence.clear() }
        #expect(try persistence.load() == tokens)
    }

    @Test func tokensThatCannotBeReadTakeItAlong() async throws {
        let rig = try RepositoryRig()
        _ = try await rig.repository.signIn(.demo())
        try rig.keychain.set(Data("not json".utf8), for: KeychainTokenPersistence.defaultKey)
        let next = try RepositoryRig(keychain: rig.keychain)
        #expect(try await next.repository.hasSession() == false)
        #expect(try savedProfile(in: rig) == nil)
    }

    // MARK: The next person

    @Test func aProfileThatWasLeftBehindIsGoneBeforeTheNextSessionStarts() async throws {
        let rig = try RepositoryRig(.init(meStatus: 500))
        try KeychainProfileStore(keychain: rig.keychain).save(Fixtures.sam)
        await #expect(throws: AppError.serverUnavailable) { try await rig.repository.signIn(.demo()) }
        #expect(try savedProfile(in: rig) == nil)
    }

    /// The sign-in works, only the name cannot be saved. The next start without a connection must not show the other one.
    @Test func aProfileThatCannotBeSavedDoesNotLeaveAnOlderOne() async throws {
        let keychain = ProfileSaveFails()
        try keychain.leaveBehind(Fixtures.sam)
        let repository = try RemoteAuthRepository(
            configuration: APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000"))),
            transport: FakeBank(), keychain: keychain
        )
        #expect(try await repository.signIn(.demo()) == Fixtures.layla)
        #expect(await repository.savedProfile() == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func anAnswerAfterALogOutIsNotSaved() async throws {
        let gate = AsyncGate()
        let rig = try RepositoryRig(.init(nextProfileWaits: gate), saved: tokens)
        let loading = Task { try await rig.repository.loadProfile() }
        await waitUntil { !rig.bank.requests(to: "/me").isEmpty }
        try await rig.repository.clearSession()
        await gate.open()
        _ = await loading.result
        #expect(try savedProfile(in: rig) == nil)
    }

    @Test(.timeLimit(.minutes(1)))
    func aLateAnswerIsNotSavedForTheNextPerson() async throws {
        let gate = AsyncGate()
        let rig = try RepositoryRig(.init(nextProfileWaits: gate), saved: tokens)
        let loading = Task { try await rig.repository.loadProfile() }
        await waitUntil { !rig.bank.requests(to: "/me").isEmpty }
        try await rig.repository.clearSession()
        rig.bank.update { $0.person = Fixtures.sam }
        _ = try await rig.repository.signIn(.demo())
        await gate.open()
        _ = await loading.result
        #expect(await rig.repository.savedProfile()?.id == Fixtures.sam.id)
    }

    // MARK: Reading

    @Test(arguments: [#"{"v":2,"id":"u","email":"e","displayName":"n","memberSince":0}"#, "not json", "{}", ""])
    func aProfileThatCannotBeReadCountsAsNone(content: String) throws {
        let keychain = InMemoryKeychain()
        try keychain.set(Data(content.utf8), for: KeychainProfileStore.key)
        #expect(KeychainProfileStore(keychain: keychain).load() == nil)
        #expect(KeychainProfileStore(keychain: FailingKeychain()).load() == nil)
    }
}

/// Everything works except removing a profile.
private struct ProfileIsStuck: KeychainStoring {
    let storage: InMemoryKeychain

    func data(for key: String) throws -> Data? { try storage.data(for: key) }
    func set(_ data: Data, for key: String) throws { try storage.set(data, for: key) }
    func remove(_ key: String) throws {
        guard key != KeychainProfileStore.key else { throw KeychainError.interactionNotAllowed }
        try storage.remove(key)
    }
}

/// Everything works except saving a profile.
private struct ProfileSaveFails: KeychainStoring {
    private let storage = InMemoryKeychain()

    func leaveBehind(_ profile: UserProfile) throws {
        try KeychainProfileStore(keychain: storage).save(profile)
    }

    func data(for key: String) throws -> Data? { try storage.data(for: key) }
    func remove(_ key: String) throws { try storage.remove(key) }
    func set(_ data: Data, for key: String) throws {
        guard key != KeychainProfileStore.key else { throw KeychainError.interactionNotAllowed }
        try storage.set(data, for: key)
    }
}
