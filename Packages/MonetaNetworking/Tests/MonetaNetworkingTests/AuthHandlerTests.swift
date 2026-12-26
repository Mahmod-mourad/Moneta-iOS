import Foundation
@testable import MonetaNetworking
import Testing

struct AuthHandlerTests {
    private struct Setup {
        let client: APIClient
        let server: FakeAuthServer
        let fixture: StoreFixture
    }

    private func makeSetup(
        server: FakeAuthServer = FakeAuthServer(),
        saved: TokenPair? = Tokens.old,
        script: RefreshScript = RefreshScript(),
        withStore: Bool = true,
        retries: Bool = false
    ) throws -> Setup {
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        if !retries { configuration.retryPolicy = .none }
        configuration.sleep = { _ in }
        let fixture = StoreFixture(saved: saved, script: script)
        let client = APIClient(
            configuration: configuration,
            transport: server,
            tokenStore: withStore ? fixture.store : nil
        )
        return Setup(client: client, server: server, fixture: fixture)
    }

    private let profile = Endpoint<EmptyResponse>.get("/me")

    // MARK: Header

    @Test func addsTheBearerHeader() async throws {
        let setup = try makeSetup()
        _ = try await setup.client.send(profile)
        #expect(setup.server.authorizations == ["Bearer access-1"])
        #expect(setup.fixture.script.calls == 0)
    }

    @Test func anEndpointThatDoesNotNeedAuthGetsNoHeaderAndLeavesTheStoreAlone() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: nil, override: 204))
        _ = try await setup.client.send(Endpoint<EmptyResponse>.post("/auth/login", requiresAuth: false))
        #expect(setup.server.authorizations == [nil])
        #expect(setup.fixture.persistence.loads == 0)
    }

    @Test func aClientWithoutAStoreSendsNoHeader() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: nil, override: 204), withStore: false)
        _ = try await setup.client.send(profile)
        #expect(setup.server.authorizations == [nil])
    }

    @Test func noSessionMeansSessionExpiredAndNothingIsSent() async throws {
        let setup = try makeSetup(saved: nil)
        await #expect(throws: APIError.sessionExpired) { try await setup.client.send(profile) }
        #expect(setup.server.requestCount == 0)
    }

    // MARK: Refresh and replay

    @Test func a401RefreshesThenReplaysWithTheNewToken() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: "access-2"))
        _ = try await setup.client.send(profile)
        #expect(setup.server.authorizations == ["Bearer access-1", "Bearer access-2"])
        #expect(setup.fixture.script.refreshTokens == ["refresh-1"])
        #expect(setup.fixture.persistence.stored == Tokens.new)
    }

    /// A request made by one person must never be sent again as another one.
    @Test func aRequestIsNotReplayedInTheSessionOfSomeoneElse() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: "access-9"))
        let store = setup.fixture.store
        setup.server.beforeNextAnswer {
            try await store.startSession(with: TokenPair(accessToken: "access-9", refreshToken: "refresh-9"))
        }
        await #expect(throws: APIError.sessionExpired) { try await setup.client.send(profile) }
        #expect(setup.server.authorizations == ["Bearer access-1"])
        #expect(try await store.accessToken() == "access-9")
    }

    /// The same after a failure of the server, where the first try got no 401.
    @Test func aRetryIsNotSentInTheSessionOfSomeoneElse() async throws {
        let setup = try makeSetup(server: FakeAuthServer(override: 503), retries: true)
        let store = setup.fixture.store
        setup.server.beforeNextAnswer {
            try await store.startSession(with: TokenPair(accessToken: "access-9", refreshToken: "refresh-9"))
        }
        await #expect(throws: APIError.sessionExpired) { try await setup.client.send(profile) }
        #expect(setup.server.authorizations == ["Bearer access-1"])
        #expect(try await store.accessToken() == "access-9")
    }

    @Test func aSecond401EndsTheSessionAndDoesNotLoop() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: nil))
        await #expect(throws: APIError.sessionExpired) { try await setup.client.send(profile) }
        #expect(setup.server.requestCount == 2)
        #expect(setup.fixture.script.calls == 1)
        #expect(try await setup.fixture.store.hasSession() == false)
        #expect(await collectedEvents(setup.fixture.store) == [.expired])
    }

    @Test func a401OnAnEndpointThatDoesNotNeedAuthIsPassedThrough() async throws {
        let setup = try makeSetup(server: FakeAuthServer(validToken: nil, override: 401))
        await #expect(throws: APIError.unauthorized) {
            try await setup.client.send(Endpoint<EmptyResponse>.post("/auth/login", requiresAuth: false))
        }
        #expect(setup.fixture.script.calls == 0)
    }

    @Test(arguments: [403, 404, 500])
    private func otherStatusesDoNotTriggerARefresh(status: Int) async throws {
        let setup = try makeSetup(server: FakeAuthServer(override: status))
        await #expect(throws: APIError.self) { try await setup.client.send(profile) }
        #expect(setup.fixture.script.calls == 0)
        #expect(setup.server.requestCount == 1)
    }

    @Test func aRefreshThatIsRejectedSurfacesSessionExpired() async throws {
        let setup = try makeSetup(script: RefreshScript([.failure(APIError.unauthorized)]))
        setup.server.accept(nil)
        await #expect(throws: APIError.sessionExpired) { try await setup.client.send(profile) }
        #expect(setup.server.requestCount == 1)
        #expect(await collectedEvents(setup.fixture.store) == [.expired])
    }

    @Test func aRefreshThatFailsOnTheNetworkSurfacesThatErrorAndKeepsTheSession() async throws {
        let setup = try makeSetup(script: RefreshScript([.failure(APIError.offline)]))
        setup.server.accept(nil)
        await #expect(throws: APIError.offline) { try await setup.client.send(profile) }
        #expect(try await setup.fixture.store.hasSession())
        #expect(await collectedEvents(setup.fixture.store).isEmpty)
    }

    // MARK: The important one

    @Test(.timeLimit(.minutes(2)), arguments: 0 ..< 25)
    func tenRequestsThatFailAtOnceCauseExactlyOneRefresh(round _: Int) async throws {
        let gate = Gate()
        let server = FakeAuthServer(validToken: "access-2")
        let setup = try makeSetup(server: server, script: RefreshScript(gate: gate))
        let client = setup.client
        let endpoint = profile
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0 ..< 10 {
                group.addTask { _ = try await client.send(endpoint) }
            }
            // Hold the refresh until every request has really been rejected.
            await waitUntil { server.rejected >= 10 }
            await gate.open()
            try await group.waitForAll()
        }
        #expect(setup.fixture.script.calls == 1)
        #expect(server.requestCount == 20)
        #expect(server.authorizations.filter { $0 == "Bearer access-1" }.count == 10)
        #expect(server.authorizations.filter { $0 == "Bearer access-2" }.count == 10)
    }
}
