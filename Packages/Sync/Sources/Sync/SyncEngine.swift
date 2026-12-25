import Core
import Foundation
import Synchronization

/// Sends the edits made on this phone and brings in what changed elsewhere. One run at a time, for one person.
///
/// The queue is the only place that holds an unsent edit, and it is saved before anything else happens. An edit
/// leaves it only after the server has it, so a crash can cause a second try but never a lost edit.
public actor SyncEngine {
    private let url: URL?
    private nonisolated let participants: Mutex<[any SyncParticipant]>
    private let backoff: SyncBackoff
    private let sleep: @Sendable (Duration) async throws -> Void
    private let logger = AppLogger.make(category: "sync")

    private var openQueue: SyncQueue?
    private var run: Task<Void, Never>?
    private var retry: Task<Void, Never>?
    private var runAgain = false
    /// How many callers of `sync()` are waiting.
    private var callers = 0
    /// Asked for while a cancelled run was ending, which will not do it any more.
    private var startAfterRun = false
    /// Readable without waiting for the actor, so that closing works at once.
    private nonisolated let closed = Mutex(false)
    private nonisolated var isClosed: Bool { closed.withLock { $0 } }
    private var failures = 0
    private var phase = SyncStatus.Phase.idle
    private var listeners: [UUID: (collection: String, stream: AsyncStream<SyncStatus>.Continuation)] = [:]

    /// - Parameter url: Where the unsent edits are kept. Nil keeps them in memory only.
    public init(url: URL?) {
        self.init(url: url, participants: [], backoff: SyncBackoff()) { try await Task.sleep(for: $0) }
    }

    init(
        url: URL?, participants: [any SyncParticipant], backoff: SyncBackoff,
        sleep: @escaping @Sendable (Duration) async throws -> Void
    ) {
        self.url = url
        self.participants = Mutex(participants)
        self.backoff = backoff
        self.sleep = sleep
    }

    /// Adds a feature. Do this before the first run, so that no edit waits for a participant that is not there.
    public nonisolated func register(_ participant: any SyncParticipant) {
        participants.withLock { $0.append(participant) }
    }

    /// Saves the edits and starts a run. When this returns, they survive the app being stopped.
    public func add(_ edits: [SyncEdit]) async throws {
        guard !isClosed else { throw CancellationError() }
        try await queue().add(edits, at: Date())
        await publish()
        start()
    }

    /// The edits the server does not have, oldest first.
    public func operations(in collection: String) async throws -> [SyncOperation] {
        try await queue().all().filter { $0.collection == collection }
    }

    /// Whether a later run has something to send. Edits that wait for the person do not count.
    public func hasUnsentEdits() async -> Bool {
        (try? await queue().all().contains { $0.state == .pending }) ?? false
    }

    /// Sends what the person decided, in the place of the edits it was made from.
    public func resolve(_ ids: [UUID], with payload: Data) async throws {
        try await queue().join(ids, into: payload)
        await publish()
        start()
    }

    /// Sends refused edits once more, unchanged and with the same ids: the server may have taken one before it refused it.
    public func retry(_ ids: [UUID]) async throws {
        for id in ids { try await queue().set(.pending, for: id) }
        await publish()
        start()
    }

    public func discard(_ ids: [UUID]) async throws {
        try await queue().remove(ids)
        await publish()
        start()
    }

    /// Runs now, or waits for the run that is going on and one more, and returns when it ended.
    /// Cancelling the caller stops the run, unless somebody else waits for it too.
    public func sync() async {
        callers += 1
        defer { callers -= 1 }
        start()
        while let run, !Task.isCancelled { await Self.end(of: run) }
        guard Task.isCancelled, callers == 1 else { return }
        run?.cancel()
        await run?.value
    }

    /// Returns early when the caller is cancelled. Waiting for the task itself would not.
    private static func end(of run: Task<Void, Never>) async {
        let (ended, end) = AsyncStream.makeStream(of: Void.self)
        Task {
            await run.value
            end.finish()
        }
        for await _ in ended {}
    }

    /// The current status first, then every change. The counts are about `collection`, the phase about the whole run.
    public func statuses(of collection: String) -> AsyncStream<SyncStatus> {
        AsyncStream { continuation in
            let id = UUID()
            listeners[id] = (collection, continuation)
            continuation.yield(SyncStatus(phase: phase))
            continuation.onTermination = { [weak self] _ in Task { await self?.forget(id) } }
            Task { await publish() }
        }
    }

    /// Stops and keeps the unsent edits. For when the session ended: a waiting retry would otherwise send this
    /// person's edits with the session of whoever signs in next.
    public nonisolated func close() {
        closed.withLock { $0 = true }
        Task { await stopIfClosed() }
    }

    /// Goes on after `close()`, when the same person signed in again.
    public nonisolated func reopen() {
        closed.withLock { $0 = false }
    }

    /// Not when it was opened again before this had its turn.
    private func stopIfClosed() {
        if isClosed { stop() }
    }

    private func stop() {
        retry?.cancel()
        run?.cancel()
    }

    /// Stops for good and deletes the unsent edits, for a log out.
    public func erase() async {
        closed.withLock { $0 = true }
        stop()
        await run?.value
        do {
            try await queue().erase()
        } catch {
            logger.error("The unsent edits could not be removed")
        }
        participants.withLock { $0 = [] }
        for listener in listeners.values { listener.stream.finish() }
        listeners = [:]
    }

    private func forget(_ id: UUID) {
        listeners[id] = nil
    }

    /// Opened when it is needed and tried again after a failure: on a locked phone the file cannot be read yet.
    private func queue() throws -> SyncQueue {
        if let openQueue { return openQueue }
        let queue = try SyncQueue.open(url: url)
        openQueue = queue
        return queue
    }
}

/// One run.
extension SyncEngine {
    private func start() {
        guard !isClosed else { return }
        retry?.cancel()
        retry = nil
        if let run {
            if run.isCancelled { startAfterRun = true } else { runAgain = true }
            return
        }
        run = Task { await runUntilDone() }
    }

    private func runUntilDone() async {
        var failure: (any Error)?
        repeat {
            runAgain = false
            failure = nil
            phase = .syncing
            await publish()
            do {
                failure = try await SyncRun(
                    participants: participants.withLock { $0 }, queue: try queue(),
                    checkOpen: { [self] in try checkOpen() }, onProgress: { [self] in await publish() }
                ).execute()
            } catch {
                failure = error
            }
        } while runAgain && failure == nil && !Task.isCancelled && !isClosed
        run = nil
        await finish(failure)
        if startAfterRun {
            startAfterRun = false
            start()
        }
    }

    private nonisolated func checkOpen() throws {
        try Task.checkCancellation()
        if isClosed { throw CancellationError() }
    }

    private func finish(_ failure: (any Error)?) async {
        guard let failure, !(failure is CancellationError), !Task.isCancelled else {
            if failure == nil { failures = 0 }
            phase = .idle
            return await publish()
        }
        let error = failure as? AppError ?? .unknown
        logger.error("A sync failed: \(error.code, privacy: .public)")
        phase = .waiting(error)
        await publish()
        // Without a session every try fails the same way. Signing in starts a new engine.
        guard error != .sessionExpired, error != .unauthorized, !isClosed, run == nil else { return }
        failures += 1
        let delay = backoff.delay(afterFailures: failures)
        retry = Task { [sleep] in
            guard (try? await sleep(delay)) != nil, !Task.isCancelled else { return }
            start()
        }
    }

    private func publish() async {
        guard !listeners.isEmpty else { return }
        let operations = try? await queue().all()
        for listener in listeners.values {
            let own = (operations ?? []).filter { $0.collection == listener.collection }
            let pending = own.count { $0.state == .pending }
            listener.stream.yield(SyncStatus(phase: phase, pending: pending, needsAttention: own.count - pending))
        }
    }
}
