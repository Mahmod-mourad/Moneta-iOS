import Core
import Foundation
import Synchronization
@testable import Sync

/// A server that remembers what it was sent and fails when told to.
final class FakeParticipant: SyncParticipant {
    struct State {
        var log: [String] = []
        /// Of every edit that was sent, also of those sent again.
        var ids: [UUID] = []
        /// Taken one by one, for the next calls to `push`.
        var answers: [Result<SyncPushResult, AppError>] = []
        var pullFailure: AppError?
        var saved: [String] = []
        var running = 0
        var mostAtOnce = 0
        var isHeld = false
        var ignoresCancellation = false
    }

    let collection: String
    let state = Mutex(State())

    init(collection: String = "notes") { self.collection = collection }

    var log: [String] { state.withLock { $0.log } }

    func answer(_ answers: Result<SyncPushResult, AppError>...) { state.withLock { $0.answers = answers } }
    func failPull(_ error: AppError?) { state.withLock { $0.pullFailure = error } }
    func hold(_ isHeld: Bool) { state.withLock { $0.isHeld = isHeld } }

    /// Like a request whose answer is already on its way.
    func finishHeldPullsAfterCancellation(_ value: Bool) { state.withLock { $0.ignoresCancellation = value } }

    func pull() async throws {
        let failure = state.withLock { state in
            state.log.append("pull")
            state.running += 1
            state.mostAtOnce = max(state.mostAtOnce, state.running)
            return state.pullFailure
        }
        defer { state.withLock { $0.running -= 1 } }
        while state.withLock({ $0.isHeld }) {
            do {
                try await Task.sleep(for: .milliseconds(1))
            } catch {
                guard state.withLock({ $0.ignoresCancellation }) else { throw error }
                await Task.yield()
            }
        }
        if let failure { throw failure }
    }

    func push(_ operation: SyncOperation) async throws -> SyncPushResult {
        let text = String(bytes: operation.payload, encoding: .utf8) ?? "?"
        return try state.withLock { state in
            state.log.append(text)
            state.ids.append(operation.id)
            return state.answers.isEmpty ? .success(.sent) : state.answers.removeFirst()
        }.get()
    }
}

/// Sleeps only until the test lets it go on, and remembers for how long it was asked to.
final class FakeSleep: Sendable {
    private let state = Mutex<(asked: [Duration], waiting: [CheckedContinuation<Void, Never>])>(([], []))

    var asked: [Duration] { state.withLock { $0.asked } }

    func callAsFunction(_ duration: Duration) async throws {
        await withCheckedContinuation { continuation in
            state.withLock { $0.asked.append(duration); $0.waiting.append(continuation) }
        }
        try Task.checkCancellation()
    }

    func wake() {
        let waiting = state.withLock { state in
            defer { state.waiting = [] }
            return state.waiting
        }
        for continuation in waiting { continuation.resume() }
    }
}

func edit(_ text: String, of document: String = "a") -> SyncEdit {
    SyncEdit(collection: "notes", documentID: document, payload: Data(text.utf8))
}

/// Polls, because the engine works in tasks of its own. Gives up after two seconds.
func eventually(_ condition: () async throws -> Bool) async rethrows -> Bool {
    for _ in 0..<1_000 {
        if try await condition() { return true }
        try? await Task.sleep(for: .milliseconds(2))
    }
    return false
}
