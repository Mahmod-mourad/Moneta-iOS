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
    private var isClosed = false
    private var failures = 0
    private var status = SyncStatus()
    private var listeners: [UUID: AsyncStream<SyncStatus>.Continuation] = [:]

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

    /// Sends an edit again that waited for the person, with another payload if they changed it.
    public func retry(_ id: UUID, payload: Data? = nil) async throws {
        try await queue().set(.pending, for: id, payload: payload)
        await publish()
        start()
    }

    public func discard(_ id: UUID) async throws {
        try await queue().remove(id)
        await publish()
        start()
    }

    /// Runs now, or waits for the run that is going on and one more, and returns when it ended.
    /// Cancelling the caller stops the run.
    public func sync() async {
        start()
        guard let run else { return }
        await withTaskCancellationHandler { await run.value } onCancel: { run.cancel() }
    }

    /// The current status first, then every change.
    public func statuses() -> AsyncStream<SyncStatus> {
        AsyncStream { continuation in
            let id = UUID()
            listeners[id] = continuation
            continuation.yield(status)
            continuation.onTermination = { [weak self] _ in Task { await self?.forget(id) } }
            Task { await publish() }
        }
    }

    /// Stops for good and deletes the unsent edits, for a log out.
    public func erase() async {
        isClosed = true
        retry?.cancel()
        run?.cancel()
        await run?.value
        do {
            try await queue().erase()
        } catch {
            logger.error("The unsent edits could not be removed")
        }
        participants.withLock { $0 = [] }
        for listener in listeners.values { listener.finish() }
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
        guard run == nil else {
            runAgain = true
            return
        }
        run = Task { await runUntilDone() }
    }

    private func runUntilDone() async {
        var failure: (any Error)?
        repeat {
            runAgain = false
            failure = nil
            status.phase = .syncing
            await publish()
            do {
                for participant in participants.withLock({ $0 }) { try await participant.pull() }
                failure = try await sendEverything()
            } catch {
                failure = error
            }
        } while runAgain && failure == nil && !Task.isCancelled && !isClosed
        run = nil
        await finish(failure)
    }

    /// Returns the last failure of a single edit, which does not stop the others.
    private func sendEverything() async throws -> (any Error)? {
        var failure: (any Error)?
        // Later edits of a document build on earlier ones, so they wait together.
        var blocked: Set<[String]> = []
        for operation in try await queue().all() {
            try Task.checkCancellation()
            let document = [operation.collection, operation.documentID]
            guard !blocked.contains(document) else { continue }
            guard operation.state == .pending,
                  let participant = participants.withLock({ all in
                      all.first { $0.collection == operation.collection }
                  })
            else {
                blocked.insert(document)
                continue
            }
            do {
                if try await send(operation, to: participant) == false { blocked.insert(document) }
            } catch let error as AppError where error == .unknown {
                // Something about this one edit. The rest may still go through.
                try await queue().countAttempt(operation.id)
                blocked.insert(document)
                failure = error
            } catch {
                if !(error is CancellationError) { try await queue().countAttempt(operation.id) }
                throw error
            }
        }
        return failure
    }

    private func send(_ operation: SyncOperation, to participant: any SyncParticipant) async throws -> Bool {
        let result = try await participant.push(operation)
        switch result {
        case .sent: try await queue().remove(operation.id)
        case .needsDecision: try await queue().set(.needsDecision, for: operation.id)
        case .refused: try await queue().set(.refused, for: operation.id)
        }
        await publish()
        return result == .sent
    }

    private func finish(_ failure: (any Error)?) async {
        guard let failure, !(failure is CancellationError), !Task.isCancelled else {
            if failure == nil { failures = 0 }
            status.phase = .idle
            return await publish()
        }
        let error = failure as? AppError ?? .unknown
        logger.error("A sync failed: \(error.code, privacy: .public)")
        status.phase = .waiting(error)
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
        if let operations = try? await queue().all() {
            status.pending = operations.count { $0.state == .pending }
            status.needsAttention = operations.count - status.pending
        }
        for listener in listeners.values { listener.yield(status) }
    }
}
