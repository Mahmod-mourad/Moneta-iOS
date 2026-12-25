import Core
import Foundation
import Sync
import Testing
@testable import Budgets

/// The feature through its own front door, with the fake server and fake notifications.
@MainActor
struct BudgetsModuleTests {
    let server = FakeBudgetServer()
    let center = FakeAlertCenter()
    let folder = URL.temporaryDirectory.appending(path: "module-\(UUID().uuidString)")

    private func module(sync: SyncEngine) throws -> BudgetsModule {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return BudgetsModule(client: server.client, folder: folder, sync: sync, sources: BudgetSources(
            spending: { _ in
                BudgetSpending(
                    items: [.init(category: "Dining", bookedAt: .now, amount: money("-90.00"))],
                    isComplete: true, isStale: false
                )
            },
            convert: { money, _ in money }, categoryName: { name, _ in name }, locale: { Locale(identifier: "en") }
        ), center: center)
    }

    @Test func aBudgetFromTheServerLeadsToAnAlertAndALogOutTakesItAllBack() async throws {
        server.change("Dining", limit: "100.00", warnAt: 85)
        let sync = SyncEngine(url: nil)
        let module = try module(sync: sync)
        #expect(await module.wantsBackgroundChecks() == false)
        await sync.sync()
        #expect(await module.wantsBackgroundChecks())
        await module.checkAlerts()
        #expect(center.visible.count == 1)
        let list = try await module.list()
        #expect(list.budgets == [
            BudgetSummary(category: "Dining", limit: money("100.00"), warnAt: 85)
        ])
        #expect(list.isComplete && !list.isStale)
        await sync.erase()
        await module.erase()
        server.fail(.notConnectedToInternet)
        let rest = try await module.list()
        #expect(rest.budgets.isEmpty)
        #expect(!rest.isComplete, "It still counts as read, so the next person would hear that they have no budgets")
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "budget-alerts.json").path))
    }

    /// The export must not say that this is everything.
    @Test func aListThatMayMissABudgetSaysSo() async throws {
        let module = try module(sync: SyncEngine(url: nil))
        server.fail(.notConnectedToInternet)
        let unknown = try await module.list()
        #expect(!unknown.isComplete && unknown.isStale)
        server.fail(nil)
        server.change("Dining", limit: "100.00")
        #expect(try await module.list().budgets.count == 1)
        server.fail(.notConnectedToInternet)
        let saved = try await module.list()
        #expect(saved.budgets.count == 1 && saved.isComplete && saved.isStale)
        server.fail(nil)
        server.change("Health", limit: "5.00", currency: "GBP")
        let unreadable = try await module.list()
        #expect(!unreadable.isComplete && !unreadable.isStale)
    }

    /// Pulling down asks the bank for the budgets too, and not only for the transactions.
    @Test func pullingDownBringsInALimitFromAnotherPhone() async throws {
        server.change("Dining", limit: "100.00")
        let sync = SyncEngine(url: nil)
        let module = try module(sync: sync)
        await sync.sync()
        server.change("Dining", limit: "300.00")
        await module.pullDown()
        #expect(module.budgets.overview?.items.map(\.budget.limit) == [money("300.00")])
    }

    @Test func aBudgetThatCannotBeReadIsNotNoBudget() async throws {
        server.change("Dining", limit: "10.00", currency: "GBP")
        let sync = SyncEngine(url: nil)
        let module = try module(sync: sync)
        await module.pullDown()
        #expect(module.budgets.overview?.missesABudget == true)
        server.change("Dining", limit: "10.00")
        await module.pullDown()
        #expect(module.budgets.overview?.missesABudget == false)
    }

    @Test func withoutPermissionThereIsNothingToCheckInTheBackground() async throws {
        server.change("Dining", limit: "100.00")
        center.set(.denied)
        let sync = SyncEngine(url: nil)
        let module = try module(sync: sync)
        await sync.sync()
        #expect(await module.wantsBackgroundChecks() == false)
    }
}
