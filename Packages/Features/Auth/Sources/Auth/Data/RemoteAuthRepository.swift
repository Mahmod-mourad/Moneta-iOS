import Core
import Foundation
import MonetaNetworking
import NetworkingBridge

/// Talks to the bank's server and keeps the session in the Keychain.
///
/// It builds two clients on purpose. The refresh call must not go through the client that uses
/// the token store, because the store is waiting for that very call.
final class RemoteAuthRepository: AuthRepository {
    private let plainClient: APIClient
    /// Carries the session: other features send their calls through it.
    let sessionClient: APIClient
    private let store: TokenStore
    private let profiles: KeychainProfileStore
    private let onPersistenceFailure: @Sendable () -> Void

    init(
        configuration: APIClientConfiguration,
        transport: any HTTPTransport,
        keychain: any KeychainStoring,
        onPersistenceFailure: @escaping @Sendable () -> Void = RemoteAuthRepository.logPersistenceFailure
    ) {
        self.onPersistenceFailure = onPersistenceFailure
        profiles = KeychainProfileStore(keychain: keychain)
        let plain = APIClient(configuration: configuration, transport: transport)
        let store = TokenStore(persistence: KeychainTokenPersistence(keychain: keychain)) { refreshToken in
            // The raw `APIError` is thrown on purpose: the store reads it to tell "the server
            // said no" (end the session) from "the network failed" (keep it).
            try await plain.send(AuthEndpoints.refresh(refreshToken))
        }
        plainClient = plain
        sessionClient = APIClient(configuration: configuration, transport: transport, tokenStore: store)
        self.store = store
    }

    func hasSession() async throws -> Bool {
        try await translating { try await store.hasSession() }
    }

    func signIn(_ credentials: Credentials) async throws -> UserProfile {
        try await translating {
            let pair = try await plainClient.send(AuthEndpoints.login(credentials))
            // One can be left if the Keychain failed when the last session ended. It must never open this person's app.
            try profiles.clear()
            try await store.startSession(with: pair)
            do {
                return try await fetchProfile()
            } catch {
                // No session may be left behind. The error from the profile call is the one the
                // caller needs, so a failure to clear is not allowed to replace it.
                try? await store.clear()
                throw error
            }
        }
    }

    func loadProfile() async throws -> UserProfile {
        try await translating { try await fetchProfile() }
    }

    func savedProfile() async -> UserProfile? {
        profiles.load()
    }

    func deleteAccount(password: String) async throws {
        do {
            _ = try await sessionClient.send(AuthEndpoints.deleteAccount(password: password))
        } catch APIError.forbidden {
            throw DeletionRefusal.wrongPassword
        } catch APIError.conflict(code: "transfer_pending") {
            throw DeletionRefusal.transferPending
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }

    func clearSession() async throws -> EndedSession {
        // Without it the server is not told, and the session still goes from this device.
        let refreshToken = try? await store.currentRefreshToken()
        try await translating { try await store.clear() }
        return EndedSession { [self] in
            guard let refreshToken else { return }
            try await translating { _ = try await plainClient.send(AuthEndpoints.logout(refreshToken: refreshToken)) }
        }
    }

    func sessionExpirations() -> AsyncStream<Void> {
        let events = store.events
        let report = onPersistenceFailure
        return AsyncStream { continuation in
            let forwarding = Task {
                for await event in events {
                    switch event {
                    case .expired: continuation.yield()
                    // Not a sign-out, but the likely cause of one at the next launch.
                    case .persistenceFailed: report()
                    }
                }
                continuation.finish()
            }
            continuation.onTermination = { _ in forwarding.cancel() }
        }
    }

    // MARK: Private

    /// No token and no error detail: only that it happened.
    private static func logPersistenceFailure() {
        AppLogger.make(category: "auth").error("The Keychain could not save or clear the session")
    }

    private func fetchProfile() async throws -> UserProfile {
        let session = try await store.currentSession()
        let dto = try await sessionClient.send(AuthEndpoints.me())
        let profile: UserProfile
        do { profile = try UserProfileMapper.profile(from: dto) } catch { throw AppError.unknown }
        if let session { await keep(profile, for: session) }
        return profile
    }

    /// For the next start. Without it that start waits for the server, so a failure is only logged.
    private func keep(_ profile: UserProfile, for session: SessionMark) async {
        do {
            // The answer can arrive after a log out, and even after the next person signed in.
            try await store.whileCurrent(session) { [profiles] in try profiles.save(profile) }
        } catch {
            AppLogger.make(category: "auth").error("The profile could not be saved for the next start")
        }
    }

    /// Everything that leaves this class is an `AppError` or a `CancellationError`.
    private func translating<Value>(_ work: () async throws -> Value) async throws -> Value {
        do {
            return try await work()
        } catch {
            throw APIErrorMapping.translate(error)
        }
    }
}
