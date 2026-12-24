@testable import Auth
import Core
import Foundation
import Synchronization

/// A scripted `AuthRepository` that remembers which calls it got and in what order.
final class FakeAuthRepository: AuthRepository {
    struct Script {
        var hasSession: Result<Bool, any Error> = .success(true)
        var signIn: Result<UserProfile, any Error> = .success(Fixtures.layla)
        var profile: Result<UserProfile, any Error> = .success(Fixtures.layla)
        var revoke: Result<Void, any Error> = .success(())
        var clear: Result<Void, any Error> = .success(())
        var delete: Result<Void, any Error> = .success(())
    }

    private struct State {
        var script: Script
        var calls: [String] = []
        var credentials: Credentials?
    }

    private let state: Mutex<State>
    /// When set, `signIn` waits here until the test opens it.
    private let signInGate: AsyncGate?
    /// When set, `revokeSession` waits here until the test opens it.
    private let revokeGate: AsyncGate?
    private let expirations: AsyncStream<Void>
    private let expirationSender: AsyncStream<Void>.Continuation

    init(_ script: Script = Script(), signInGate: AsyncGate? = nil, revokeGate: AsyncGate? = nil) {
        state = Mutex(State(script: script))
        self.signInGate = signInGate
        self.revokeGate = revokeGate
        (expirations, expirationSender) = AsyncStream.makeStream(of: Void.self)
    }

    var calls: [String] { state.withLock { $0.calls } }
    var receivedCredentials: Credentials? { state.withLock { $0.credentials } }

    func expireSession() {
        expirationSender.yield()
    }

    func hasSession() async throws -> Bool {
        try record("hasSession") { $0.hasSession }
    }

    func signIn(_ credentials: Credentials) async throws -> UserProfile {
        state.withLock { $0.credentials = credentials }
        await signInGate?.wait()
        return try record("signIn") { $0.signIn }
    }

    func loadProfile() async throws -> UserProfile {
        try record("loadProfile") { $0.profile }
    }

    func revokeSession() async throws {
        await revokeGate?.wait()
        try record("revokeSession") { $0.revoke }
    }

    func clearSession() async throws {
        try record("clearSession") { $0.clear }
    }

    func deleteAccount(password: String) async throws {
        try record("deleteAccount") { $0.delete }
    }

    func sessionExpirations() -> AsyncStream<Void> {
        expirations
    }

    private func record<Value>(
        _ name: String,
        _ pick: (Script) -> Result<Value, any Error>
    ) throws -> Value {
        let result = state.withLock { state in
            state.calls.append(name)
            return pick(state.script)
        }
        return try result.get()
    }
}
