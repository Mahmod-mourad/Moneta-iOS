import Core
import Foundation
import Testing
@testable import Sync

struct SyncStopTests {
    let server = FakeParticipant()
    let sleep = FakeSleep()
    let url = URL.temporaryDirectory.appending(path: "sync-\(UUID().uuidString)/queue.store")

    private func engine() -> SyncEngine {
        let sleep = sleep
        return SyncEngine(url: url, participants: [server], backoff: SyncBackoff(jitter: { 1 })) {
            try await sleep($0)
        }
    }

    private func left(_ engine: SyncEngine) async throws -> [String] {
        try await engine.operations(in: "notes").map { String(bytes: $0.payload, encoding: .utf8) ?? "?" }
    }

    @Test func cancellingTheCallerStopsTheRunAndKeepsTheEdit() async throws {
        server.hold(true)
        let engine = engine()
        try await engine.add([edit("1")])
        let caller = Task { await engine.sync() }
        #expect(await eventually { server.log == ["pull"] })
        caller.cancel()
        await caller.value
        #expect(try await left(engine) == ["1"])
        #expect(sleep.asked.isEmpty)
    }

    /// The app goes to the background and comes back at once: the second request must not be lost with the first run.
    @Test func aSyncAskedForWhileACancelledRunEndsStillHappens() async throws {
        server.hold(true)
        let engine = engine()
        try await engine.add([edit("1")])
        let caller = Task { await engine.sync() }
        #expect(await eventually { server.log == ["pull"] })
        server.finishHeldPullsAfterCancellation(true)
        caller.cancel()
        try await Task.sleep(for: .milliseconds(20))
        let second = Task { await engine.sync() }
        try await Task.sleep(for: .milliseconds(20))
        server.hold(false)
        await caller.value
        await second.value
        #expect(try await left(engine).isEmpty)
    }

    /// The background task of the system runs out while the person pulls to refresh.
    @Test func cancellingOneCallerLeavesTheRunToTheOther() async throws {
        server.hold(true)
        let engine = engine()
        let first = Task { await engine.sync() }
        #expect(await eventually { server.log == ["pull"] })
        let second = Task { await engine.sync() }
        try await Task.sleep(for: .milliseconds(20))
        try await engine.add([edit("1")])
        first.cancel()
        await first.value
        server.hold(false)
        await second.value
        #expect(try await left(engine).isEmpty)
    }

    /// Someone else signed in while a retry was waiting.
    @Test func aClosedEngineSendsNothingAndKeepsTheEdits() async throws {
        server.failPull(.serverUnavailable)
        let engine = engine()
        try await engine.add([edit("1")])
        #expect(await eventually { sleep.asked.count == 1 })
        server.failPull(nil)
        let before = server.log
        engine.close()
        sleep.wake()
        await engine.sync()
        try await Task.sleep(for: .milliseconds(20))
        #expect(server.log == before)
        #expect(try await left(self.engine()) == ["1"])
    }

    /// The session ended, and the same person signed in again.
    @Test func aReopenedEngineSendsWhatWasLeft() async throws {
        server.failPull(.sessionExpired)
        let engine = engine()
        try await engine.add([edit("1")])
        engine.close()
        server.failPull(nil)
        await engine.sync()
        #expect(try await left(engine) == ["1"])
        engine.reopen()
        await engine.sync()
        #expect(try await left(engine).isEmpty)
        #expect(server.state.withLock { Set($0.ids).count } == 1)
    }

    @Test func reopeningAtOnceIsNotUndoneByTheClosing() async throws {
        for number in 0..<50 {
            let engine = SyncEngine(url: nil, participants: [server], backoff: SyncBackoff()) { _ in }
            engine.close()
            engine.reopen()
            try await engine.add([edit("\(number)")])
            await engine.sync()
            #expect(try await left(engine).isEmpty)
        }
    }

    @Test func aLogOutDeletesTheEditsAndSendsNothingMore() async throws {
        server.failPull(.offline)
        let engine = engine()
        try await engine.add([edit("1")])
        await engine.erase()
        server.failPull(nil)
        await engine.sync()
        await #expect(throws: (any Error).self) { try await engine.add([edit("2")]) }
        #expect(!server.log.contains("1"))
        #expect(try await left(self.engine()).isEmpty)
    }
}
