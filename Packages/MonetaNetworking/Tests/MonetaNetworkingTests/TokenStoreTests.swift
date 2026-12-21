import Foundation
@testable import MonetaNetworking
import Testing

struct TokenStoreTests {
    private typealias Failure = InMemoryTokenPersistence.Failure

    // MARK: Loading

    @Test func hasNoSessionWhenNothingIsSaved() async throws {
        let fixture = StoreFixture(saved: nil)
        #expect(try await fixture.store.hasSession() == false)
        #expect(try await fixture.store.currentRefreshToken() == nil)
    }

    @Test func loadsSavedTokensOnceAndKeepsThem() async throws {
        let fixture = StoreFixture()
        #expect(try await fixture.store.hasSession())
        #expect(try await fixture.store.accessToken() == "access-1")
        #expect(try await fixture.store.currentRefreshToken() == "refresh-1")
        #expect(fixture.persistence.loads == 1)
    }

    @Test func aFailedLoadIsReportedAndTriedAgainNextTime() async throws {
        let fixture = StoreFixture()
        fixture.persistence.fail(.load)
        await #expect(throws: Failure.self) { try await fixture.store.hasSession() }
        fixture.persistence.fail(.load, false)
        #expect(try await fixture.store.hasSession())
        #expect(fixture.persistence.loads == 2)
    }

    // MARK: Starting and ending a session

    @Test func startSessionSavesAndKeepsTheTokens() async throws {
        let fixture = StoreFixture(saved: nil)
        try await fixture.store.startSession(with: Tokens.old)
        #expect(fixture.persistence.stored == Tokens.old)
        #expect(try await fixture.store.accessToken() == "access-1")
    }

    @Test func startSessionThatCannotSaveChangesNothing() async throws {
        let fixture = StoreFixture(saved: nil)
        fixture.persistence.fail(.save)
        await #expect(throws: Failure.self) { try await fixture.store.startSession(with: Tokens.old) }
        #expect(try await fixture.store.hasSession() == false)
    }

    @Test func clearRemovesTheSessionWithoutAnExpiredEvent() async throws {
        let fixture = StoreFixture()
        try await fixture.store.clear()
        #expect(try await fixture.store.hasSession() == false)
        #expect(fixture.persistence.stored == nil)
        #expect(await collectedEvents(fixture.store).isEmpty)
    }

    @Test func clearEmptiesMemoryEvenWhenTheKeychainFails() async throws {
        let fixture = StoreFixture()
        _ = try await fixture.store.hasSession()
        fixture.persistence.fail(.clear)
        await #expect(throws: Failure.self) { try await fixture.store.clear() }
        #expect(try await fixture.store.accessToken() == nil)
    }

    // MARK: Refreshing

    @Test func refreshReturnsTheNewAccessTokenAndSavesThePair() async throws {
        let fixture = StoreFixture()
        let token = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        #expect(token == "access-2")
        #expect(fixture.script.refreshTokens == ["refresh-1"])
        #expect(fixture.persistence.stored == Tokens.new)
    }

    @Test func staleTokenCheckSkipsTheRefreshWhenSomeoneAlreadyDidIt() async throws {
        let fixture = StoreFixture(saved: Tokens.new)
        let token = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        #expect(token == "access-2")
        #expect(fixture.script.calls == 0)
    }

    @Test func refreshWithoutASessionIsSessionExpired() async {
        let fixture = StoreFixture(saved: nil)
        await #expect(throws: APIError.sessionExpired) {
            try await fixture.store.refreshedAccessToken(replacing: "access-1")
        }
        #expect(fixture.script.calls == 0)
    }

    @Test func aSaveFailureAfterARefreshStillSucceedsAndIsReported() async throws {
        let fixture = StoreFixture()
        _ = try await fixture.store.hasSession()
        fixture.persistence.fail(.save)
        let token = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        #expect(token == "access-2")
        #expect(try await fixture.store.accessToken() == "access-2")
        #expect(await collectedEvents(fixture.store) == [.persistenceFailed])
    }

    // MARK: Rejection ends the session

    @Test(arguments: [
        APIError.unauthorized, .forbidden, .validation(status: 400, code: nil), .validation(status: 422, code: nil),
        .sessionExpired
    ])
    private func aRejectedRefreshEndsTheSession(rejection: APIError) async throws {
        let fixture = StoreFixture(script: RefreshScript([.failure(rejection)]))
        await #expect(throws: APIError.sessionExpired) {
            try await fixture.store.refreshedAccessToken(replacing: "access-1")
        }
        #expect(try await fixture.store.hasSession() == false)
        #expect(fixture.persistence.stored == nil)
        #expect(await collectedEvents(fixture.store) == [.expired])
    }

    @Test func afterARejectionTheRefresherIsNotCalledAgain() async {
        let fixture = StoreFixture(script: RefreshScript([.failure(APIError.unauthorized)]))
        _ = try? await fixture.store.refreshedAccessToken(replacing: "access-1")
        await #expect(throws: APIError.sessionExpired) {
            try await fixture.store.refreshedAccessToken(replacing: "access-1")
        }
        #expect(fixture.script.calls == 1)
    }

    // MARK: Network trouble keeps the session

    @Test(arguments: [
        APIError.offline, .timeout, .server(status: 500), .server(status: 503),
        .rateLimited(retryAfter: nil), .transport(code: -1200), .decoding
    ])
    private func aNetworkFailureKeepsTheSession(failure: APIError) async throws {
        let fixture = StoreFixture(script: RefreshScript([.failure(failure)]))
        await #expect(throws: failure) { try await fixture.store.refreshedAccessToken(replacing: "access-1") }
        #expect(try await fixture.store.accessToken() == "access-1")
        #expect(fixture.persistence.stored == Tokens.old)
        #expect(await collectedEvents(fixture.store).isEmpty)
    }

    @Test func aLaterRefreshWorksAfterANetworkFailure() async throws {
        let fixture = StoreFixture(script: RefreshScript([.failure(APIError.offline)]))
        _ = try? await fixture.store.refreshedAccessToken(replacing: "access-1")
        let token = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        #expect(token == "access-2")
        #expect(fixture.script.calls == 2)
    }

    @Test func aRefresherThatIsCancelledKeepsTheSession() async throws {
        let fixture = StoreFixture(script: RefreshScript([.failure(CancellationError())]))
        await #expect(throws: CancellationError.self) {
            try await fixture.store.refreshedAccessToken(replacing: "access-1")
        }
        #expect(try await fixture.store.accessToken() == "access-1")
        #expect(await collectedEvents(fixture.store).isEmpty)
    }

    // MARK: Invalidate

    @Test func invalidateEndsTheSessionOnlyForTheMatchingToken() async throws {
        let fixture = StoreFixture()
        await fixture.store.invalidate(ifAccessToken: "something-else")
        #expect(try await fixture.store.hasSession())
        await fixture.store.invalidate(ifAccessToken: "access-1")
        #expect(try await fixture.store.hasSession() == false)
        #expect(await collectedEvents(fixture.store) == [.expired])
    }
}
