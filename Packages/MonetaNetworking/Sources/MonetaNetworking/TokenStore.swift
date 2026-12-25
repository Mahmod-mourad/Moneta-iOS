/// Something the app should react to.
public enum SessionEvent: Sendable, Equatable {
    /// The server refused to renew the session. The user must sign in again.
    case expired
    /// The tokens changed in memory but could not be written to or removed from storage.
    case persistenceFailed
}

/// Owns the session's tokens and makes sure a refresh happens once, however many requests ask.
///
/// When several requests get a 401 at the same time, the first one starts a refresh and the
/// others wait for it. See ADR 005.
public actor TokenStore {
    /// Session news, such as ``SessionEvent/expired``. Read it from one place only.
    public nonisolated let events: AsyncStream<SessionEvent>

    private struct Flight {
        let id: Int
        let generation: Int
        let task: Task<TokenPair, any Error>
    }

    private let persistence: any TokenPersistence
    private let refresh: @Sendable (String) async throws -> TokenPair
    private let continuation: AsyncStream<SessionEvent>.Continuation

    private var tokens: TokenPair?
    private var isLoaded = false
    private var flight: Flight?
    private var nextFlightID = 0
    /// Goes up whenever the session is replaced or ended, so a refresh that was already running
    /// can tell that its answer no longer belongs to the current session.
    private var generation = 0
    /// How many callers joined a refresh that was already running. Tests use it to wait.
    private(set) var joinedCount = 0

    /// - Parameters:
    ///   - persistence: Where the tokens are kept between launches.
    ///   - refresh: Trades a refresh token for a new pair. It must not use this
    ///     store's session, because it is what renews it.
    public init(persistence: any TokenPersistence, refresh: @escaping @Sendable (String) async throws -> TokenPair) {
        (events, continuation) = AsyncStream.makeStream(of: SessionEvent.self, bufferingPolicy: .bufferingNewest(16))
        self.persistence = persistence
        self.refresh = refresh
    }

    // MARK: Session

    public func hasSession() throws -> Bool {
        try loadIfNeeded()
        return tokens != nil
    }

    public func currentRefreshToken() throws -> String? {
        try loadIfNeeded()
        return tokens?.refreshToken
    }

    /// Starts a session after sign-in. Nothing changes if the tokens cannot be saved.
    public func startSession(with pair: TokenPair) throws {
        try persistence.save(pair)
        tokens = pair
        isLoaded = true
        generation += 1
    }

    /// Ends the session on purpose, for example at sign-out. This sends no ``SessionEvent/expired``.
    public func clear() throws {
        tokens = nil
        isLoaded = true
        generation += 1
        try persistence.clear()
    }

    // MARK: Used by the request chain

    func accessToken() throws -> String? {
        try loadIfNeeded()
        return tokens?.accessToken
    }

    /// The access token and the session it belongs to.
    func currentAccess() throws -> (token: String, session: Int)? {
        try loadIfNeeded()
        return tokens.map { ($0.accessToken, generation) }
    }

    /// Returns an access token that is not `stale`, refreshing once if that is needed.
    ///
    /// - Parameter session: The session the request was made in. If someone else signed in since, the request is not
    ///   theirs and gets no token.
    func refreshedAccessToken(replacing stale: String, in session: Int? = nil) async throws -> String {
        try loadIfNeeded()
        guard let current = tokens, session == nil || session == generation else { throw APIError.sessionExpired }
        // Someone already refreshed: the token that just got a 401 is not the current one.
        if current.accessToken != stale { return current.accessToken }
        let running: Flight
        if let existing = flight, existing.generation == generation {
            joinedCount += 1
            running = existing
        } else {
            running = startRefresh(using: current.refreshToken)
        }
        do {
            let pair = try await running.task.value
            try Task.checkCancellation()
            return pair.accessToken
        } catch {
            try Task.checkCancellation()
            throw error
        }
    }

    /// Ends the session if `token` is still the current access token.
    func invalidate(ifAccessToken token: String) {
        guard tokens?.accessToken == token else { return }
        endSession()
    }

    func finishEvents() {
        continuation.finish()
    }

    // MARK: Private

    private func loadIfNeeded() throws {
        guard !isLoaded else { return }
        tokens = try persistence.load()
        isLoaded = true
    }

    /// The refresh runs in its own task, so one caller being cancelled cannot cancel it for the others.
    private func startRefresh(using refreshToken: String) -> Flight {
        nextFlightID += 1
        let id = nextFlightID
        let startedIn = generation
        let refresh = refresh
        let task = Task {
            let outcome: Result<TokenPair, any Error>
            do { outcome = try await .success(refresh(refreshToken)) } catch { outcome = .failure(error) }
            return try self.finish(outcome, flight: id, startedIn: startedIn)
        }
        let started = Flight(id: id, generation: startedIn, task: task)
        flight = started
        return started
    }

    private func finish(
        _ outcome: Result<TokenPair, any Error>,
        flight id: Int,
        startedIn: Int
    ) throws -> TokenPair {
        if flight?.id == id { flight = nil }
        // The session was cleared or replaced while the refresh ran. Its answer is not ours to use.
        guard startedIn == generation else { throw APIError.sessionExpired }
        switch outcome {
        case let .success(pair):
            tokens = pair
            do { try persistence.save(pair) } catch { continuation.yield(.persistenceFailed) }
            return pair
        case let .failure(error):
            guard Self.isRejection(error) else { throw error }
            endSession()
            throw APIError.sessionExpired
        }
    }

    private func endSession() {
        tokens = nil
        isLoaded = true
        generation += 1
        do { try persistence.clear() } catch { continuation.yield(.persistenceFailed) }
        continuation.yield(.expired)
    }

    /// The server said no, as opposed to the network failing. Only a "no" ends the session.
    private static func isRejection(_ error: any Error) -> Bool {
        switch error as? APIError {
        case .unauthorized, .forbidden, .validation, .sessionExpired: true
        default: false
        }
    }
}

/// One session, from a sign-in until it ends. Renewed tokens still belong to the same session.
public struct SessionMark: Sendable, Equatable {
    fileprivate let generation: Int
}

/// For data that is saved next to the tokens and has to go with them, such as the signed-in person's name.
extension TokenStore {
    /// The session that is current now. Nil when there is none.
    public func currentSession() throws -> SessionMark? {
        try loadIfNeeded()
        return tokens == nil ? nil : SessionMark(generation: generation)
    }

    /// Runs `work` if `session` is still the current one. The session cannot end or be replaced meanwhile, so an answer
    /// that arrives late never saves anything after a sign-out, or for the person before.
    ///
    /// - Returns: False when the session is over. `work` did not run then.
    @discardableResult
    public func whileCurrent(_ session: SessionMark, _ work: @Sendable () throws -> Void) rethrows -> Bool {
        guard tokens != nil, session.generation == generation else { return false }
        try work()
        return true
    }
}
