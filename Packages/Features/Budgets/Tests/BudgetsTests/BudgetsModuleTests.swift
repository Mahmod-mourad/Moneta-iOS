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
        #expect(try await module.list() == [
            BudgetSummary(category: "Dining", limit: money("100.00"), warnAt: 85)
        ])
        await sync.erase()
        await module.erase()
        #expect(center.visible.isEmpty)
        #expect(try await module.list().isEmpty)
        #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "budget-alerts.json").path))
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
