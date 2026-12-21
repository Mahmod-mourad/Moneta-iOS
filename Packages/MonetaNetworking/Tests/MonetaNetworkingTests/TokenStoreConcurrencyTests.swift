import Foundation
@testable import MonetaNetworking
import Testing

struct TokenStoreConcurrencyTests {
    /// A store whose refresh call is held at a gate, so callers can pile up behind it.
    private func heldFixture(saved: TokenPair? = Tokens.old) -> (StoreFixture, Gate) {
        let gate = Gate()
        return (StoreFixture(saved: saved, script: RefreshScript(gate: gate)), gate)
    }

    @Test(.timeLimit(.minutes(1)))
    func tenCallersShareOneRefresh() async throws {
        let (fixture, gate) = heldFixture()
        let store = fixture.store
        let tokens = try await withThrowingTaskGroup(of: String.self) { group in
            for _ in 0 ..< 10 {
                group.addTask { try await store.refreshedAccessToken(replacing: "access-1") }
            }
            await waitForJoins(store, count: 9)
            await gate.open()
            return try await group.reduce(into: []) { $0.append($1) }
        }
        #expect(tokens == Array(repeating: "access-2", count: 10))
        #expect(fixture.script.calls == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aCallerThatArrivesAfterTheRefreshFinishedDoesNotStartAnother() async throws {
        let fixture = StoreFixture()
        _ = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        let late = try await fixture.store.refreshedAccessToken(replacing: "access-1")
        #expect(late == "access-2")
        #expect(fixture.script.calls == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func aCancelledWaiterGetsCancellationAndTheOthersStillSucceed() async throws {
        let (fixture, gate) = heldFixture()
        let store = fixture.store
        let starter = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        let waiter = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        let survivor = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        await waitForJoins(store, count: 2)
        waiter.cancel()
        await gate.open()
        await #expect(throws: CancellationError.self) { try await waiter.value }
        #expect(try await starter.value == "access-2")
        #expect(try await survivor.value == "access-2")
        #expect(fixture.script.calls == 1)
    }

    @Test(.timeLimit(.minutes(1)))
    func cancellingTheCallerThatStartedTheRefreshDoesNotKillItForOthers() async throws {
        let (fixture, gate) = heldFixture()
        let store = fixture.store
        let starter = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        let other = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        await waitForJoins(store, count: 1)
        starter.cancel()
        await gate.open()
        await #expect(throws: CancellationError.self) { try await starter.value }
        #expect(try await other.value == "access-2")
        #expect(fixture.persistence.stored == Tokens.new)
    }

    @Test(.timeLimit(.minutes(1)))
    func clearDuringARefreshLeavesNoSessionAndSavesNothing() async throws {
        let (fixture, gate) = heldFixture()
        let store = fixture.store
        let refreshing = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        await waitUntil { fixture.script.calls > 0 }
        try await store.clear()
        await gate.open()
        await #expect(throws: APIError.sessionExpired) { try await refreshing.value }
        #expect(try await store.hasSession() == false)
        #expect(fixture.persistence.stored == nil)
        #expect(fixture.persistence.saves == 0)
    }

    @Test(.timeLimit(.minutes(1)))
    func aNewSignInDuringARefreshIsNotOverwritten() async throws {
        let (fixture, gate) = heldFixture()
        let store = fixture.store
        let refreshing = Task { try await store.refreshedAccessToken(replacing: "access-1") }
        await waitUntil { fixture.script.calls > 0 }
        let signedIn = TokenPair(accessToken: "access-9", refreshToken: "refresh-9")
        try await store.startSession(with: signedIn)
        await gate.open()
        await #expect(throws: APIError.sessionExpired) { try await refreshing.value }
        #expect(try await store.accessToken() == "access-9")
        #expect(fixture.persistence.stored == signedIn)
    }
}
