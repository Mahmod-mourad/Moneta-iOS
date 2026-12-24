@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Testing

struct RemoteAuthRepositorySessionTests {
    private let stale = TokenPair(accessToken: "stale-token", refreshToken: "refresh-1")
    private let current = TokenPair(accessToken: "access-1", refreshToken: "refresh-1")

    // MARK: Saved session

    @Test func knowsWhetherASessionIsSaved() async throws {
        #expect(try await RepositoryRig().repository.hasSession() == false)
        #expect(try await RepositoryRig(saved: current).repository.hasSession())
    }

    @Test func loadsTheProfileWithTheSavedToken() async throws {
        let rig = try RepositoryRig(saved: current)
        #expect(try await rig.repository.loadProfile() == Fixtures.layla)
        #expect(rig.bank.requests(to: "/me").first?.value(forHTTPHeaderField: "Authorization") == "Bearer access-1")
    }

    @Test func aKeychainThatCannotBeReadComesBackAsUnknown() async throws {
        let rig = try RepositoryRig()
        let repository = try RemoteAuthRepository(
            configuration: APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000"))),
            transport: rig.bank,
            keychain: FailingKeychain()
        )
        await #expect(throws: AppError.unknown) { try await repository.hasSession() }
    }

    // MARK: Silent refresh

    @Test func anExpiredAccessTokenIsRenewedAndTheRequestIsRepeated() async throws {
        let rig = try RepositoryRig(saved: stale)
        #expect(try await rig.repository.loadProfile() == Fixtures.layla)
        #expect(rig.bank.requests.compactMap(\.url?.path) == ["/me", "/auth/refresh", "/me"])
        #expect(rig.bank.requests(to: "/me").last?.value(forHTTPHeaderField: "Authorization") == "Bearer access-2")
        #expect(try rig.storedPair == TokenPair(accessToken: "access-2", refreshToken: "refresh-2"))
    }

    @Test func theRefreshRequestSendsTheRefreshTokenAndNoAccessToken() async throws {
        let rig = try RepositoryRig(saved: stale)
        _ = try await rig.repository.loadProfile()
        let refresh = try #require(rig.bank.requests(to: "/auth/refresh").first)
        #expect(refresh.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(try refresh.jsonStrings == ["refreshToken": "refresh-1"])
    }

    @Test(.timeLimit(.minutes(1)))
    func aRefreshTheServerRefusesEndsTheSessionAndTellsTheApp() async throws {
        let rig = try RepositoryRig(.init(refreshStatus: 401), saved: stale)
        var expirations = rig.repository.sessionExpirations().makeAsyncIterator()
        await #expect(throws: AppError.sessionExpired) { try await rig.repository.loadProfile() }
        #expect(try rig.storedPair == nil)
        #expect(await expirations.next() != nil)
    }

    @Test func aRefreshThatFailsOnTheServerKeepsTheSession() async throws {
        let rig = try RepositoryRig(.init(refreshStatus: 503), saved: stale)
        await #expect(throws: AppError.serverUnavailable) { try await rig.repository.loadProfile() }
        #expect(try rig.storedPair == stale)
    }

    // MARK: Ending the session

    @Test func revokingSendsTheRefreshTokenAndNoAccessToken() async throws {
        let rig = try RepositoryRig(saved: current)
        try await rig.repository.clearSession().revoke()
        #expect(try rig.storedPair == nil)
        let logout = try #require(rig.bank.requests(to: "/auth/logout").first)
        #expect(logout.value(forHTTPHeaderField: "Authorization") == nil)
        #expect(try logout.jsonStrings == ["refreshToken": "refresh-1"])
    }

    @Test func revokingWithoutASessionSendsNothing() async throws {
        let rig = try RepositoryRig()
        try await rig.repository.clearSession().revoke()
        #expect(rig.bank.requests.isEmpty)
    }

    @Test func aServerThatFailsToRevokeIsReported() async throws {
        let rig = try RepositoryRig(.init(logoutStatus: 500), saved: current)
        await #expect(throws: AppError.serverUnavailable) { try await rig.repository.clearSession().revoke() }
    }

    @Test func clearingRemovesTheSessionFromThisDevice() async throws {
        let rig = try RepositoryRig(saved: current)
        try await rig.repository.clearSession()
        #expect(try rig.storedPair == nil)
        #expect(try await rig.repository.hasSession() == false)
    }
}
