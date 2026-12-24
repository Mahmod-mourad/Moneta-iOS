import Core
import Foundation
import Testing
import UserNotifications
@testable import Budgets

/// An alert waits for the end of the quiet hours, and until then the person changes their mind, often without a connection.
struct WaitingAlertTests {
    let budgets = FakeBudgets([budget(), budget("Dining")])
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

    /// Quiet hours until 8:00, and "near" waits for them.
    private func oneWaits() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-85.00")])
        try await check().execute()
        #expect(await center.waiting() == [near: moment("2026-12-16T08:00:00Z")])
    }

    enum Connection: CaseIterable { case good, savedRows, none }

    private func set(_ connection: Connection) {
        spending.set([entry("-85.00")], isStale: connection == .savedRows)
        spending.setBroken(connection == .none)
    }

    @Test(arguments: Connection.allCases, [6, 10])
    func newQuietHoursMoveIt(connection: Connection, end: Int) async throws {
        try await oneWaits()
        set(connection)
        try await save { $0.quietHours.end = end * 60 }
        try? await check().execute()
        #expect(await center.waiting() == [near: moment("2026-12-16T\(end < 10 ? "0" : "")\(end):00:00Z")])
        set(.good)
        try await check(at: "2026-12-16T01:00:00Z").execute()
        #expect(center.posted.count == 1)
        #expect(center.moves == 1, "Nothing changed any more")
    }

    /// It is not quiet yet, but it will be at the time the alert was planned for.
    @Test func newQuietHoursAroundThePlannedTimeMoveItWithoutAConnection() async throws {
        try await oneWaits()
        set(.none)
        try await save { $0.quietHours = QuietHours(isOn: true, start: 7 * 60, end: 12 * 60) }
        try? await check().execute()
        #expect(await center.waiting() == [near: moment("2026-12-16T12:00:00Z")])
    }

    @Test(arguments: Connection.allCases) func switchedOffItDoesNotCome(connection: Connection) async throws {
        try await oneWaits()
        set(connection)
        try await save { $0.isNearOn = false }
        try? await check().execute()
        #expect(await center.waiting().isEmpty)
        #expect(await memory.known().isEmpty)
    }

    @Test(arguments: Connection.allCases) func aRemovedBudgetTellsNothing(connection: Connection) async throws {
        try await oneWaits()
        set(connection)
        try await budgets.set(nil, for: "Groceries")
        try? await check().execute()
        #expect(await center.waiting().isEmpty)
    }

    @Test func budgetsThatCannotBeReadTakeNothingBack() async throws {
        try await oneWaits()
        budgets.setBroken(true)
        try? await check().execute()
        #expect(await Set(center.waiting().keys) == [near])
    }

    /// Without the transactions nobody knows whether it is still true, so it keeps its time until they are read.
    @Test func quietHoursThatAreOverTellItOnceItIsKnownToBeTrue() async throws {
        try await oneWaits()
        set(.savedRows)
        try await save { $0.quietHours.isOn = false }
        try await check().execute()
        #expect(await Set(center.waiting().keys) == [near])
        set(.good)
        try await check().execute()
        #expect(await center.waiting() == [near: moment("2026-12-15T23:30:00Z")])
        try await check().execute()
        #expect(center.posted.count == 1 && center.moves == 1)
    }

    /// It is due, and the system has not shown it yet. Giving it again would ring twice.
    @Test func oneThatIsDueIsNotGivenAgain() async throws {
        try await oneWaits()
        try await check(at: "2026-12-16T08:00:00Z").execute()
        #expect(center.posted.count == 1)
    }

    @Test func lastMonthsAlertFollowsTheNewQuietHoursToo() async throws {
        try await save { $0.quietHours.isOn = true }
        spending.set([entry("-120.00", on: "2026-12-31T20:00:00Z")])
        try await check(at: "2026-12-31T23:00:00Z").execute()
        try await save { $0.quietHours.end = 10 * 60 }
        try await check(at: "2027-01-01T00:30:00Z").execute()
        #expect(await center.waiting() == [reached: moment("2027-01-01T10:00:00Z")])
        try await save { $0.quietHours.isOn = false }
        try await check(at: "2027-01-01T00:40:00Z").execute()
        #expect(await center.waiting() == [reached: moment("2027-01-01T00:40:00Z")])
        #expect(center.posted.count == 1, "Written again, it would have the numbers of January")
    }

    /// The app goes to the background while the system is asked.
    @Test func oneThatCouldNotBeMovedCanStillBeSwitchedOff() async throws {
        try await oneWaits()
        try await save { $0.quietHours.isOn = false }
        center.refuse(near)
        await #expect(throws: AppError.unknown) { try await check().execute() }
        #expect(await center.waiting().count == 1)
        try await save { $0.isNearOn = false }
        try await check().execute()
        #expect(await center.waiting().isEmpty)
    }

    /// Logging out closes the check while the system is moving the alert. The next person must not get it.
    @Test func closedWhileItIsMovedItIsTakenBack() async throws {
        try await oneWaits()
        let check = check()
        center.whenPosted { check.close() }
        try await save { $0.quietHours.end = 10 * 60 }
        try? await check.execute()
        #expect(center.moves == 1)
        #expect(await center.waiting().isEmpty)
    }

    /// iOS keeps the words, what a tap opens and the time.
    @Test func theSystemsRequestKeepsItsWordsWhenItMoves() throws {
        let content = UNMutableNotificationContent()
        content.title = "Groceries"
        content.body = "85%"
        content.userInfo = BudgetLink.userInfo(for: "Groceries")
        let first = SystemAlertCenter.request(near, content, at: Date(timeIntervalSinceNow: 600))
        let later = Date(timeIntervalSinceNow: 7_200)
        let moved = SystemAlertCenter.request(near, first.content, at: later)
        #expect(moved.identifier == first.identifier)
        #expect(moved.content.title == "Groceries" && moved.content.body == "85%")
        #expect(moved.content.userInfo.count == first.content.userInfo.count)
        #expect(SystemAlertCenter.date(of: moved) == later)
        let trigger = try #require(moved.trigger as? UNTimeIntervalNotificationTrigger)
        #expect(abs(trigger.timeInterval - 7_200) < 5)
        #expect(SystemAlertCenter.request(near, content, at: nil).trigger == nil)
    }
}
