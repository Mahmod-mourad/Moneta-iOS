import Core
import Foundation
import Testing
@testable import Sync

/// Two features that share one run.
struct SyncRunTests {
    let notes = FakeParticipant()
    let budgets = FakeParticipant(collection: "budgets")
    let sleep = FakeSleep()

    private func engine() -> SyncEngine {
        let sleep = sleep
        return SyncEngine(url: nil, participants: [budgets, notes], backoff: SyncBackoff()) { try await sleep($0) }
    }

    private func addBoth(_ engine: SyncEngine) async throws {
        let limit = SyncEdit(collection: "budgets", documentID: "a", payload: Data("limit".utf8))
        try await engine.add([edit("note"), limit])
        await engine.sync()
    }

    /// For example a server without budgets, or one that sends something unreadable.
    @Test(arguments: [AppError.notFound, .serverUnavailable, .unknown])
    func aFeatureThatCannotBeReadDoesNotHoldBackTheOther(error: AppError) async throws {
        budgets.failPull(error)
        let engine = engine()
        try await addBoth(engine)
        #expect(notes.log.contains("note"))
        #expect(!budgets.log.contains("limit"))
        #expect(try await engine.operations(in: "notes").isEmpty)
        #expect(try await engine.operations(in: "budgets").count == 1)
        #expect(await eventually { !sleep.asked.isEmpty }, "it is tried again")
    }

    @Test(arguments: [AppError.offline, .sessionExpired])
    func withoutAConnectionOrASessionTheRunEnds(error: AppError) async throws {
        budgets.failPull(error)
        let engine = engine()
        try await addBoth(engine)
        #expect(notes.log.isEmpty)
    }
}
