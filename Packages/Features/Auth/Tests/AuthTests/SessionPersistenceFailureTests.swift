@testable import Auth
import Core
import Foundation
import MonetaNetworking
import Synchronization
import Testing

/// Reads work, writes fail: what a full or locked Keychain looks like after sign-in.
private struct ReadOnlyKeychain: KeychainStoring {
    let stored: InMemoryKeychain

    func data(for key: String) throws -> Data? { try stored.data(for: key) }
    func set(_: Data, for _: String) throws { throw KeychainError.interactionNotAllowed }
    func remove(_: String) throws { throw KeychainError.interactionNotAllowed }
}

private final class Counter: Sendable {
    private let count = Mutex(0)
    var value: Int { count.withLock { $0 } }
    func add() { count.withLock { $0 += 1 } }
}

@MainActor
struct SessionPersistenceFailureTests {
    @Test(.timeLimit(.minutes(1)))
    func aRenewedSessionThatCannotBeSavedIsReportedAndDoesNotSignOut() async throws {
        let stored = InMemoryKeychain()
        try KeychainTokenPersistence(keychain: stored)
            .save(TokenPair(accessToken: "access-0", refreshToken: "refresh-1"))
        let failures = Counter()
        let expirations = Counter()
        var configuration = try APIClientConfiguration(baseURL: #require(URL(string: "http://localhost:3000")))
        configuration.retryPolicy = .none
        let repository = RemoteAuthRepository(
            configuration: configuration,
            transport: FakeBank(),
            keychain: ReadOnlyKeychain(stored: stored),
            onPersistenceFailure: { failures.add() }
        )
        let stream = repository.sessionExpirations()
        let watching = Task { for await _ in stream { expirations.add() } }
        defer { watching.cancel() }

        #expect(try await repository.loadProfile() == Fixtures.layla)

        await waitUntil { failures.value > 0 }
        #expect(failures.value == 1)
        #expect(expirations.value == 0)
    }
}
