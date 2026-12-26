/// Everything the use cases need from the server and the stored session. The Data layer
/// implements it. Each method throws only `AppError` or `CancellationError`.
protocol AuthRepository: Sendable {
    /// Whether a session is saved on this device.
    func hasSession() async throws -> Bool

    /// Signs in, saves the session and loads the profile. If any step fails, no session is left behind.
    func signIn(_ credentials: Credentials) async throws -> UserProfile

    /// The profile of the signed-in user. Renews the access token on its own when it must.
    /// Throws `AppError.sessionExpired` when the session ended and cannot be renewed.
    func loadProfile() async throws -> UserProfile

    /// The profile this phone kept from the last time, without asking the server. Nil when there is none.
    func savedProfile() async -> UserProfile?

    /// Deletes the account on the server. Also throws ``DeletionRefusal``, when the server would not do it.
    func deleteAccount(password: String) async throws

    /// Removes the session from this device. The server still knows it until the result is used.
    @discardableResult
    func clearSession() async throws -> EndedSession

    /// One value each time the server ends the session and it cannot be renewed.
    func sessionExpirations() -> AsyncStream<Void>
}

/// A session that this device no longer has.
struct EndedSession: Sendable {
    /// Tells the server to end it too.
    let revoke: @Sendable () async throws -> Void
}
