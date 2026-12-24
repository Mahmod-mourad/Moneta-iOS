import Core
import Foundation
import Testing
@testable import Budgets

/// Quiet hours, new settings and the end of a session.
struct CheckAlertsClosingTests {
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

    /// The limit is reached in the last evening of the month, and the app is opened after midnight.
    @Test func anAlertThatWaitsOverTheEndOfTheMonthIsStillGiven() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-120.00", on: "2026-12-31T20:00:00Z")])
        try await check(at: "2026-12-31T23:00:00Z").execute()
        try await check(at: "2027-01-01T00:30:00Z").execute()
        #expect(await center.waiting() == [reached])
    }

    @Test func aWaitingAlertFollowsTheNewQuietHours() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        let check = check()
        try await check.execute()
        try await save { $0.quietHours.end = 9 * 60 }
        try await check.executeAfterNewSettings()
        #expect(center.posted.last == .init(id: near, date: moment("2026-12-16T09:00:00Z")))
        try await save { $0.quietHours.isOn = false }
        try await check.executeAfterNewSettings()
        #expect(center.posted.last == .init(id: near, date: nil))
        #expect(center.posted.count == 3)
    }

    @Test func aWaitingAlertThatIsSwitchedOffDoesNotCome() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        let check = check()
        try await check.execute()
        try await save { $0.isNearOn = false }
        try await check.executeAfterNewSettings()
        #expect(center.visible.isEmpty)
        #expect(center.posted.count == 1)
    }

    @Test func aDeliveredAlertIsNotRepeatedAfterNewSettings() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        let check = check()
        try await check.execute()
        center.deliver()
        try await save { $0.quietHours.isOn = false }
        try await check.executeAfterNewSettings()
        #expect(center.posted.count == 1)
    }

    @Test func whatTheSystemDidNotTakeIsTriedAgain() async throws {
        center.refuse(near)
        spending.set([entry("-85.00")])
        let check = check()
        await #expect(throws: AppError.unknown) { try await check.execute() }
        #expect(await memory.known().isEmpty)
        center.refuse(nil)
        try await check.execute()
        #expect(center.posted.map(\.id) == [near])
    }

    @Test func nothingIsGivenAfterItIsClosed() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        check.close()
        try await check.execute()
        #expect(center.posted.isEmpty)
    }

    /// The log out comes while the transactions are being read.
    @Test func aCheckThatIsGoingOnGivesNothingWhenItIsClosed() async throws {
        spending.set([entry("-85.00")])
        spending.hold(true)
        let check = check()
        let running = Task { try await check.execute() }
        while spending.reads == 0 { await Task.yield() }
        check.close()
        spending.hold(false)
        await #expect(throws: CancellationError.self) { try await running.value }
        #expect(center.posted.isEmpty)
        #expect(await memory.known().isEmpty)
    }

    @Test func whoSignsInAgainIsToldAgain() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        try await check.execute()
        check.close()
        center.removeAll()
        await check.forget()
        check.reopen()
        try await check.execute()
        #expect(center.visible == [near])
    }
}
