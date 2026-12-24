import Core
import Foundation
import Testing
@testable import Budgets

/// What a person sees over a longer time, with quiet hours, new settings and missing rows. Each of these was wrong once.
struct AlertHistoryTests {
    let budgets = FakeBudgets([budget()])
    let spending = FakeSpending()
    let center = FakeAlertCenter()
    let memory = AlertFile(url: nil)
    private let near = "budget.2026-12.Groceries.near"
    private let reached = "budget.2026-12.Groceries.reached"

    private func check(at now: String = "2026-12-15T23:30:00Z") -> CheckAlertsUseCase {
        let load = LoadBudgetsUseCase(
            repository: budgets, spending: spending.source, convert: convert,
            now: { moment(now) }, calendar: { calendar() }
        )
        return CheckAlertsUseCase(load: load, memory: memory, center: center) { alert, _ in
            AlertMessage(id: alert.id, title: "", body: "", category: alert.category)
        }
    }

    private func save(_ change: (inout AlertSettings) -> Void) async throws {
        var settings = await memory.settings()
        change(&settings)
        try await memory.save(settings)
    }

    /// Told in the afternoon, over the limit at night, and then "reached" is switched off.
    @Test func anAlertThatWasSeenIsNotToldAgain() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        try await check(at: "2026-12-15T14:00:00Z").execute()
        center.deliver()
        spending.set([entry("-120.00")])
        try await check().execute()
        #expect(await center.waiting() == [reached])
        try await save { $0.isReachedOn = false }
        try await check().executeAfterNewSettings()
        #expect(center.posted.count { $0.id == near } == 1)
        #expect(await center.waiting().isEmpty)
    }

    @Test(arguments: [(false, false), (true, true)])
    func withoutEveryRowOnlyWhatIsSwitchedOffIsTakenBack(isComplete: Bool, isStale: Bool) async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        try await check().execute()
        spending.set([entry("-10.00")], isComplete: isComplete, isStale: isStale)
        try await save { $0.quietHours.end = 9 * 60 }
        try await check().executeAfterNewSettings()
        #expect(await center.waiting() == [near])
        try await save { $0.isNearOn = false }
        try await check().executeAfterNewSettings()
        #expect(await center.waiting().isEmpty, "It was switched off and would still come")
    }

    @Test func savedRowsGiveNoAlertAndTakeNoneBack() async throws {
        spending.set([entry("-85.00")])
        try await check(at: "2026-12-15T12:00:00Z").execute()
        spending.set([entry("-10.00")], isStale: true)
        try await check(at: "2026-12-15T12:00:00Z").execute()
        #expect(center.visible == [near])
        spending.set([entry("-300.00")], isStale: true)
        try await check(at: "2026-12-15T12:00:00Z").execute()
        #expect(center.posted.count == 1)
    }

    /// The limit is reached on the last evening, and the budget is removed just after midnight.
    @Test func aRemovedBudgetTellsNothingInTheMorning() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-120.00", on: "2026-12-31T20:00:00Z")])
        try await check(at: "2026-12-31T23:00:00Z").execute()
        try await budgets.set(nil, for: "Groceries")
        try await check(at: "2027-01-01T00:30:00Z").execute()
        #expect(await center.waiting().isEmpty)
    }

    @Test func offAndOnAgainInOneNightKeepsIt() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        try await check().execute()
        try await save { $0.isNearOn = false }
        try await check().executeAfterNewSettings()
        try await check().execute()
        try await save { $0.isNearOn = true }
        try await check().executeAfterNewSettings()
        #expect(await center.waiting() == [near])
    }

    /// The log out comes while the system is taking the alert.
    @Test func anAlertThatWasTakenWhileClosingGoesAgain() async throws {
        spending.set([entry("-85.00")])
        let check = check(at: "2026-12-15T12:00:00Z")
        center.whenPosted { check.close() }
        try await check.execute()
        #expect(center.posted.count == 1)
        #expect(center.visible.isEmpty)
    }

    /// 300 made-up months. An alert is repeated only after it was untrue, and what is shown is true.
    @Test func anyHistoryTellsEachThingOnce() async throws {
        for seed in 0..<300 { try await Self.history(seed: UInt64(seed)) }
    }

    private static func history(seed: UInt64) async throws {
        var random = Seeded(state: seed &+ 99)
        let one = AlertHistoryTests()
        let check = one.check(at: "2026-12-15T12:00:00Z")
        var wasUntrue: Set<String> = [one.near, one.reached]
        for _ in 0..<25 {
            let amount = Int.random(in: 0...140, using: &random)
            let isComplete = Int.random(in: 0..<4, using: &random) != 0
            one.spending.set([entry("-\(amount).00")], isComplete: isComplete)
            let before = one.center.posted.count
            try await check.execute()
            let new = one.center.posted[before...].map(\.id)
            guard isComplete else {
                #expect(new.isEmpty)
                continue
            }
            if amount < 80 { wasUntrue.insert(one.near) }
            if amount < 100 { wasUntrue.insert(one.reached) }
            for id in new { #expect(wasUntrue.remove(id) != nil, "seed \(seed): \(id) twice") }
            let allowed: Set<String> = amount >= 100 ? [one.reached] : amount >= 80 ? [one.near] : []
            #expect(one.center.visible.isSubset(of: allowed), "seed \(seed)")
        }
    }
}

private struct Seeded: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
        return state ^ (state >> 31)
    }
}
