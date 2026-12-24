import Core
import Foundation
import Testing
@testable import Budgets

struct CheckAlertsTests {
    let budgets = FakeBudgets([budget()])
    let spending = FakeSpending()
    let center = FakeAlertCenter()
    let memory = AlertFile(url: nil)

    private func check(at now: String = "2026-12-15T12:00:00Z", memory: AlertFile? = nil) -> CheckAlertsUseCase {
        let load = LoadBudgetsUseCase(
            repository: budgets, spending: spending.source, convert: convert,
            now: { moment(now) }, calendar: { calendar() }
        )
        return CheckAlertsUseCase(load: load, memory: memory ?? self.memory, center: center) { alert, _ in
            AlertMessage(id: alert.id, title: "", body: "", category: alert.category)
        }
    }

    private let near = "budget.2026-12.Groceries.near"
    private let reached = "budget.2026-12.Groceries.reached"

    @Test func eachStepIsToldOnce() async throws {
        let check = check()
        spending.set([entry("-79.99")])
        try await check.execute()
        #expect(center.posted.isEmpty)
        spending.set([entry("-80.00")])
        try await check.execute()
        try await check.execute()
        #expect(center.posted.map(\.id) == [near])
        spending.set([entry("-80.00"), entry("-20.00")])
        try await check.execute()
        try await check.execute()
        #expect(center.posted.map(\.id) == [near, reached])
        // The stronger one took the place of the weaker one.
        #expect(center.visible == [reached])
    }

    @Test func aRelaunchDoesNotTellAgain() async throws {
        let file = URL.temporaryDirectory.appending(path: "alerts-\(UUID().uuidString)/alerts.json")
        spending.set([entry("-85.00")])
        try await check(memory: AlertFile(url: file)).execute()
        try await check(memory: AlertFile(url: file)).execute()
        #expect(center.posted.count == 1)
    }

    @Test func manyChecksAtOnceTellOnce() async throws {
        spending.set([entry("-85.00")])
        let check = check()
        try await withThrowingTaskGroup(of: Void.self) { group in
            for _ in 0..<20 { group.addTask { try await check.execute() } }
            try await group.waitForAll()
        }
        #expect(center.posted.count == 1)
    }

    @Test func aRefundTakesItBackAndTheNextPaymentTellsAgain() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        try await check.execute()
        spending.set([entry("-85.00"), entry("30.00")])
        try await check.execute()
        #expect(center.visible.isEmpty)
        spending.set([entry("-85.00"), entry("30.00"), entry("-30.00")])
        try await check.execute()
        #expect(center.posted.count == 2)
    }

    @Test func aNewMonthStartsAgain() async throws {
        spending.set([entry("-85.00"), entry("-90.00", on: "2027-01-03T12:00:00Z")])
        try await check().execute()
        try await check(at: "2027-01-04T12:00:00Z").execute()
        #expect(center.posted.map(\.id) == [near, "budget.2027-01.Groceries.near"])
        #expect(center.visible == ["budget.2027-01.Groceries.near"])
    }

    @Test func incompleteTransactionsTellNothingAndTakeNothingBack() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        try await check.execute()
        spending.set([], isComplete: false)
        try await check.execute()
        #expect(center.visible == [near])
        spending.set([entry("-300.00")], isComplete: false)
        try await check.execute()
        #expect(center.posted.count == 1)
    }

    @Test(arguments: [AlertPermission.notAsked, .denied])
    func withoutPermissionNothingIsPostedAndItIsToldLater(permission: AlertPermission) async throws {
        center.set(permission)
        spending.set([entry("-85.00")])
        let check = check()
        try await check.execute()
        #expect(center.posted.isEmpty)
        #expect(center.questions == 0)
        #expect(spending.reads == 0)
        center.set(.allowed)
        try await check.execute()
        #expect(center.posted.count == 1)
    }

    @Test func inQuietHoursItWaitsForTheEnd() async throws {
        var settings = AlertSettings()
        settings.quietHours.isOn = true
        try await memory.save(settings)
        spending.set([entry("-85.00")])
        try await check(at: "2026-12-15T23:30:00Z").execute()
        #expect(center.posted == [.init(id: near, date: moment("2026-12-16T08:00:00Z"))])
    }

    @Test func aRemovedBudgetTakesItsAlertBack() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        try await check.execute()
        try await budgets.set(nil, for: "Groceries")
        try await check.execute()
        #expect(center.visible.isEmpty)
    }

    @Test func afterALogOutNothingIsLeftAndNothingComes() async throws {
        let check = check()
        spending.set([entry("-85.00")])
        try await check.execute()
        await check.stop()
        #expect(center.visible.isEmpty)
        spending.set([entry("-185.00")])
        try await check.execute()
        #expect(center.posted.count == 1)
    }

    @Test func aFailedReadIsReportedAndTheNextCheckWorks() async throws {
        let check = check()
        spending.setBroken(true)
        await #expect(throws: AppError.offline) { try await check.execute() }
        spending.setBroken(false)
        spending.set([entry("-85.00")])
        try await check.execute()
        #expect(center.posted.count == 1)
    }
}
