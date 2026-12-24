import Core
import Foundation
import Testing
@testable import Sync

struct SyncEngineTests {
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

    @Test func bringsInChangesFirstAndSendsTheEditsInOrder() async throws {
        let engine = engine()
        try await engine.add([edit("1"), edit("2", of: "b"), edit("3")])
        await engine.sync()
        #expect(server.log.prefix(4) == ["pull", "1", "2", "3"])
        #expect(try await left(engine).isEmpty)
    }

    @Test func anEditSurvivesARelaunchAndIsSentThen() async throws {
        server.failPull(.offline)
        try await engine().add([edit("1"), edit("2")])

        let relaunched = engine()
        #expect(try await left(relaunched) == ["1", "2"])
        server.failPull(nil)
        await relaunched.sync()
        #expect(try await left(relaunched).isEmpty)
    }

    @Test func aLostConnectionKeepsTheRestAndTriesAgainLater() async throws {
        server.answer(.success(.sent), .failure(.offline))
        let engine = engine()
        try await engine.add([edit("1"), edit("2"), edit("3")])
        #expect(await eventually { sleep.asked == [.seconds(2)] })
        #expect(try await left(engine) == ["2", "3"])
        #expect(try await engine.operations(in: "notes").map(\.attempts) == [1, 0])

        sleep.wake()
        #expect(try await eventually { try await left(engine).isEmpty })
        #expect(server.log == ["pull", "1", "2", "pull", "2", "3"])
    }

    @Test func theWaitGrowsWithEveryFailureAndStartsAgainAfterASuccess() async throws {
        server.failPull(.serverUnavailable)
        let engine = engine()
        for count in 1...3 {
            await engine.sync()
            #expect(await eventually { sleep.asked.count == count })
        }
        #expect(sleep.asked == [.seconds(2), .seconds(4), .seconds(8)])
        server.failPull(nil)
        await engine.sync()
        server.failPull(.timeout)
        await engine.sync()
        #expect(await eventually { sleep.asked.last == .seconds(2) })
    }

    @Test func theWaitHasALimit() {
        let backoff = SyncBackoff(jitter: { 1 })
        #expect(backoff.delay(afterFailures: 1_000) == .seconds(300))
        #expect(SyncBackoff().delay(afterFailures: 1) >= .seconds(1.6))
    }

    /// Without a session no try can work, so asking again and again would only cost battery.
    @Test func anEndedSessionIsNotTriedAgain() async throws {
        server.failPull(.sessionExpired)
        let engine = engine()
        try await engine.add([edit("1")])
        await engine.sync()
        #expect(sleep.asked.isEmpty)
        #expect(try await left(engine) == ["1"])
    }

    @Test func anEditThatNeedsADecisionHoldsBackOnlyItsOwnDocument() async throws {
        server.answer(.success(.needsDecision))
        let engine = engine()
        try await engine.add([edit("1"), edit("2"), edit("3", of: "b")])
        await engine.sync()
        #expect(server.log.filter { $0 != "pull" } == ["1", "3"])
        let first = try #require(try await engine.operations(in: "notes").first)
        #expect(first.state == .needsDecision)

        try await engine.retry(first.id, payload: Data("1, decided".utf8))
        #expect(try await eventually { try await left(engine).isEmpty })
        #expect(server.log.filter { $0 != "pull" } == ["1", "3", "1, decided", "2"])
    }

    @Test func aRefusedEditStaysUntilItIsDiscarded() async throws {
        server.answer(.success(.refused))
        let engine = engine()
        try await engine.add([edit("1")])
        #expect(await engine.hasUnsentEdits())
        await engine.sync()
        #expect(await !engine.hasUnsentEdits())
        await engine.sync()
        #expect(server.log.filter { $0 == "1" }.count == 1)
        try await engine.discard(try #require(try await engine.operations(in: "notes").first).id)
        #expect(try await left(engine).isEmpty)
    }

    /// One edit the server chokes on must not keep the others on the phone for ever.
    @Test func anUnknownFailureOfOneEditDoesNotStopTheOthers() async throws {
        server.answer(.failure(.unknown))
        let engine = engine()
        try await engine.add([edit("1"), edit("2", of: "b")])
        #expect(await eventually { sleep.asked.count == 1 })
        #expect(try await left(engine) == ["1"])
    }

    @Test func callsAtTheSameTimeNeverRunTwoSyncs() async throws {
        let engine = engine()
        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<20 { group.addTask { await engine.sync() } }
        }
        #expect(server.state.withLock { $0.mostAtOnce } == 1)
        #expect(server.log.count < 20)
    }

    @Test func anEditMadeDuringARunIsSentToo() async throws {
        server.hold(true)
        let engine = engine()
        try await engine.add([edit("1")])
        #expect(await eventually { server.log == ["pull"] })
        try await engine.add([edit("2")])
        server.hold(false)
        #expect(try await eventually { try await left(engine).isEmpty })
        #expect(server.log.filter { $0 != "pull" } == ["1", "2"])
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

    @Test func theStatusCountsWhatWaitsAndWhatNeedsThePerson() async throws {
        server.answer(.success(.refused), .failure(.offline))
        let engine = engine()
        var statuses = await engine.statuses().makeAsyncIterator()
        #expect(await statuses.next() == SyncStatus())
        try await engine.add([edit("1"), edit("2", of: "b")])
        let expected = SyncStatus(phase: .waiting(.offline), pending: 1, needsAttention: 1)
        var last: SyncStatus?
        while last != expected, let next = await statuses.next() { last = next }
        #expect(last == expected)
    }

    /// A cache may be thrown away. This file may not: the edits in it are nowhere else.
    @Test func aFileThatCannotBeOpenedIsAnErrorAndIsKept() async throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("not a database".utf8).write(to: url)
        await #expect(throws: (any Error).self) { try await engine().add([edit("1")]) }
        #expect(try Data(contentsOf: url) == Data("not a database".utf8))
    }

    /// Forty edits over a connection that drops every third call: each arrives once and in order.
    @Test func aFlakyConnectionLosesAndRepeatsNothing() async throws {
        let answers: [Result<SyncPushResult, AppError>] = (0..<60).map {
            $0 % 3 == 2 ? .failure(.offline) : .success(.sent)
        }
        server.state.withLock { $0.answers = answers }
        let engine = engine()
        try await engine.add((0..<40).map { edit("\($0)", of: "\($0 % 4)") })
        var rounds = 0
        while try await !left(engine).isEmpty, rounds < 60 {
            await engine.sync()
            rounds += 1
        }
        let pushed = server.log.filter { $0 != "pull" }
        let sent = zip(pushed, answers).compactMap { text, answer in (try? answer.get()) != nil ? text : nil }
        #expect(sent.prefix(40) == (0..<40).map(String.init)[...])
        #expect(sent.count == 40)
    }
}
