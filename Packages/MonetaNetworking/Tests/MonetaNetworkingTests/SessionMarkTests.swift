import Foundation
@testable import MonetaNetworking
import Testing

/// Data that is saved next to the tokens has to go with them. A request that began in one session can be answered in
/// the next one, or when there is none.
struct SessionMarkTests {
    @Test func thereIsNoSessionWithoutTokens() async throws {
        #expect(try await StoreFixture(saved: nil).store.currentSession() == nil)
        #expect(try await StoreFixture().store.currentSession() != nil)
    }

    @Test func renewedTokensBelongToTheSameSession() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        _ = try await store.refreshedAccessToken(replacing: "access-1")
        #expect(try await store.currentSession() == session)
        #expect(await store.whileCurrent(session) {})
    }

    @Test func workForTheCurrentSessionRunsOnce() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        let runs = Counter()
        #expect(await store.whileCurrent(session) { runs.increment() })
        #expect(runs.value == 1)
    }

    @Test func nothingIsDoneForASessionThatWasLeft() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        try await store.clear()
        let runs = Counter()
        #expect(await store.whileCurrent(session) { runs.increment() } == false)
        #expect(runs.value == 0)
    }

    @Test func nothingIsDoneForAnEarlierPersonInTheSessionOfTheNext() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        try await store.clear()
        try await store.startSession(with: Tokens.new)
        let runs = Counter()
        #expect(await store.whileCurrent(session) { runs.increment() } == false)
        #expect(runs.value == 0)
        #expect(try await store.currentSession() != session)
    }

    @Test func nothingIsDoneForASessionThatTheServerEnded() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        await store.invalidate(ifAccessToken: "access-1")
        #expect(await store.whileCurrent(session) {} == false)
    }

    @Test func whatTheWorkThrowsIsPassedOn() async throws {
        let store = StoreFixture().store
        let session = try #require(try await store.currentSession())
        await #expect(throws: InMemoryTokenPersistence.Failure.self) {
            try await store.whileCurrent(session) { throw InMemoryTokenPersistence.Failure() }
        }
    }
}
