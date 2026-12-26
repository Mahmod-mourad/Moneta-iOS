import Foundation
import Testing
@testable import MonetaNetworking
import Synchronization

/// Two fixed token pairs: what the user has, and what a refresh gives back.
enum Tokens {
    static let old = TokenPair(accessToken: "access-1", refreshToken: "refresh-1")
    static let new = TokenPair(accessToken: "access-2", refreshToken: "refresh-2")
}

/// A `TokenPersistence` that lives in memory, counts its calls, and can be told to fail.
final class InMemoryTokenPersistence: TokenPersistence {
    enum Operation: Sendable { case load, save, clear }

    struct Failure: Error, Equatable {}

    private struct State {
        var pair: TokenPair?
        var loads = 0
        var saves = 0
        var clears = 0
        var failing: Set<Operation> = []
    }

    private let state: Mutex<State>

    init(_ pair: TokenPair? = nil) {
        state = Mutex(State(pair: pair))
    }

    var stored: TokenPair? { state.withLock { $0.pair } }
    var loads: Int { state.withLock { $0.loads } }
    var saves: Int { state.withLock { $0.saves } }
    var clears: Int { state.withLock { $0.clears } }

    func fail(_ operation: Operation, _ shouldFail: Bool = true) {
        state.withLock { state in
            if shouldFail { state.failing.insert(operation) } else { state.failing.remove(operation) }
        }
    }

    func load() throws -> TokenPair? {
        try state.withLock { state in
            state.loads += 1
            if state.failing.contains(.load) { throw Failure() }
            return state.pair
        }
    }

    func save(_ pair: TokenPair) throws {
        try state.withLock { state in
            state.saves += 1
            if state.failing.contains(.save) { throw Failure() }
            state.pair = pair
        }
    }

    func clear() throws {
        try state.withLock { state in
            state.clears += 1
            if state.failing.contains(.clear) { throw Failure() }
            state.pair = nil
        }
    }
}

/// A thread-safe counter.
final class Counter: Sendable {
    private let count = Mutex(0)

    @discardableResult
    func increment() -> Int {
        count.withLock { value in
            value += 1
            return value
        }
    }

    var value: Int { count.withLock { $0 } }
}

/// Holds callers until a test lets them go.
actor Gate {
    private var isOpen = false
    private var waiters: [CheckedContinuation<Void, Never>] = []

    func wait() async {
        if isOpen { return }
        await withCheckedContinuation { waiters.append($0) }
    }

    func open() {
        isOpen = true
        let released = waiters
        waiters = []
        for waiter in released { waiter.resume() }
    }
}

/// A scripted refresh call. It records the refresh token it was given, waits for the gate when
/// there is one, then answers with the next scripted result (or ``Tokens/new`` when none is left).
final class RefreshScript: Sendable {
    private struct State {
        var results: [Result<TokenPair, any Error>]
        var tokens: [String] = []
    }

    private let state: Mutex<State>
    private let gate: Gate?

    init(_ results: [Result<TokenPair, any Error>] = [], gate: Gate? = nil) {
        state = Mutex(State(results: results))
        self.gate = gate
    }

    var calls: Int { state.withLock { $0.tokens.count } }
    var refreshTokens: [String] { state.withLock { $0.tokens } }

    func refresh(_ refreshToken: String) async throws -> TokenPair {
        state.withLock { $0.tokens.append(refreshToken) }
        await gate?.wait()
        let next: Result<TokenPair, any Error> = state.withLock { state in
            state.results.isEmpty ? .success(Tokens.new) : state.results.removeFirst()
        }
        return try next.get()
    }
}

/// Waits until `condition` is true. It gives up after `timeout` and says so, so a broken test does not hang.
/// The time is long because a busy machine on GitHub once needed more than ten seconds.
func waitUntil(
    timeout: Duration = .seconds(60), location: SourceLocation = #_sourceLocation, _ condition: () async -> Bool
) async {
    let deadline = ContinuousClock.now + timeout
    while await !condition(), ContinuousClock.now < deadline {
        try? await Task.sleep(for: .milliseconds(1))
    }
    if await !condition() { Issue.record("Gave up waiting after \(timeout)", sourceLocation: location) }
}

extension TokenStore {
    /// The token alone. The app always asks for it together with its session.
    func accessToken() throws -> String? { try currentAccess()?.token }
}

/// Waits until `count` callers have joined a refresh that is already running.
func waitForJoins(_ store: TokenStore, count: Int) async {
    await waitUntil { await store.joinedCount >= count }
}

/// Closes the event stream and returns everything that was sent on it.
func collectedEvents(_ store: TokenStore) async -> [SessionEvent] {
    await store.finishEvents()
    var events: [SessionEvent] = []
    for await event in store.events { events.append(event) }
    return events
}

/// A store wired to in-memory parts, for tests.
struct StoreFixture {
    let store: TokenStore
    let persistence: InMemoryTokenPersistence
    let script: RefreshScript

    init(saved: TokenPair? = Tokens.old, script: RefreshScript = RefreshScript()) {
        let persistence = InMemoryTokenPersistence(saved)
        self.persistence = persistence
        self.script = script
        store = TokenStore(persistence: persistence, refresh: { try await script.refresh($0) })
    }
}
