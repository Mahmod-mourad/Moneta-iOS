import Core
import Foundation
import Sync
import Testing
@testable import Budgets

/// One phone against the fake server, through the real store, queue and engine.
struct BudgetSyncTests {
    let server = FakeBudgetServer()
    let folder = URL.temporaryDirectory.appending(path: "budgets-\(UUID().uuidString)")

    struct Phone {
        let sync: SyncEngine
        let budgets: SyncedBudgetsRepository
    }

    /// Started again with the same folder, it is the app after a relaunch.
    private func launch() throws -> Phone {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let sync = SyncEngine(url: folder.appending(path: "queue.store"))
        let file = folder.appending(path: "budgets.store")
        let store = Task<BudgetStore?, Never> { try? BudgetStore.open(url: file) }
        let participant = BudgetParticipant(client: server.client, store: store)
        sync.register(participant)
        return Phone(
            sync: sync, budgets: SyncedBudgetsRepository(store: store, sync: sync, participant: participant)
        )
    }

    @Test func aBudgetMadeOfflineIsThereAfterARelaunchAndIsSentLater() async throws {
        server.fail(.notConnectedToInternet)
        try await launch().budgets.set(budget("Dining", "120.50", warnAt: 90), for: "Dining")
        let relaunched = try launch()
        #expect(try await relaunched.budgets.all() == [
            SavedBudget(budget: budget("Dining", "120.50", warnAt: 90), state: .pending)
        ])
        server.fail(nil)
        await relaunched.sync.sync()
        #expect(try await relaunched.budgets.all().map(\.state) == [.synced])
        let saved = try #require(server.entry("Dining"))
        #expect((saved.limit, saved.currency, saved.warnAt) == ("120.50", "EUR", 90))
    }

    /// Nobody may be told that they have no budgets by a phone that never reached the bank.
    @Test func noBudgetsIsOnlySaidWhenTheBankSaidSo() async throws {
        server.fail(.notConnectedToInternet)
        let phone = try launch()
        let load = LoadBudgetsUseCase(repository: phone.budgets, spending: FakeSpending().source, convert: convert)
        await #expect(throws: AppError.offline) { try await load.execute() }
        server.fail(nil)
        #expect(try await load.execute().items.isEmpty)
        server.fail(.notConnectedToInternet)
        let relaunched = LoadBudgetsUseCase(
            repository: try launch().budgets, spending: FakeSpending().source, convert: convert
        )
        #expect(try await relaunched.execute().items.isEmpty, "It was told once, and that is still known")
    }

    /// The export asks the bank outside of a sync run, so its answer can be older than what was just sent.
    @Test func anOldListDoesNotReplaceANewerLimit() async throws {
        server.change("Dining", limit: "200.00")
        let phone = try launch()
        await phone.sync.sync()
        let answer = server.holdNextList()
        async let reading: Void = phone.budgets.participant.pull()
        await answer.untilItIsOnItsWay()
        try await phone.budgets.set(budget("Dining", "300.00"), for: "Dining")
        await phone.sync.sync()
        #expect(server.entry("Dining")?.limit == "300.00")
        answer.release()
        try await reading
        #expect(try await phone.budgets.all().map(\.budget.limit) == [money("300.00")])
    }

    @Test func aLargeLimitIsSentWithoutSeparators() async throws {
        let phone = try launch()
        try await phone.budgets.set(budget("Rent", "12345.6", .egp), for: "Rent")
        await phone.sync.sync()
        #expect(server.entry("Rent")?.limit == "12345.60")
        #expect(server.entry("Rent")?.currency == "EGP")
    }

    @Test func aRemovedBudgetIsGoneAndCanBeSetAgain() async throws {
        let phone = try launch()
        try await phone.budgets.set(budget("Dining"), for: "Dining")
        await phone.sync.sync()
        server.fail(.notConnectedToInternet)
        try await phone.budgets.set(nil, for: "Dining")
        #expect(try await phone.budgets.all().isEmpty)
        server.fail(nil)
        await phone.sync.sync()
        #expect(try await phone.budgets.all().isEmpty)
        #expect(server.entry("Dining")?.version == 2)
        try await phone.budgets.set(budget("Dining", "9.00"), for: "Dining")
        await phone.sync.sync()
        #expect(server.entry("Dining")?.limit == "9.00")
        #expect(server.entry("Dining")?.version == 3)
    }

    /// The server saved it and the answer was lost. Sending it again must not make a second change.
    @Test func aLostAnswerDoesNotChangeItTwice() async throws {
        let phone = try launch()
        server.loseNextAnswer()
        try await phone.budgets.set(budget(), for: "Groceries")
        await phone.sync.sync()
        await phone.sync.sync()
        #expect(server.changes == 1)
        #expect(server.puts == 1, "The list shows that it is there already")
        #expect(try await phone.budgets.all().map(\.state) == [.synced])
    }

    /// The answer is lost, someone else changes the budget, and only then the phone tries again.
    @Test func aLostAnswerDoesNotUndoALaterChange() async throws {
        let phone = try launch()
        server.fail(.notConnectedToInternet)
        try await phone.budgets.set(budget("Dining", "30.00"), for: "Dining")
        await phone.sync.sync()
        server.fail(nil)
        server.loseNextAnswer()
        await phone.sync.sync()
        server.change("Dining", limit: "45.00")
        await phone.sync.sync()
        #expect(server.changes == 1)
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "45.00"), state: .synced)])
    }

    @Test func aChangeFromAnotherPhoneArrives() async throws {
        let phone = try launch()
        server.change("Travel", limit: "800.00", currency: "USD", warnAt: 70)
        await phone.sync.sync()
        #expect(try await phone.budgets.all().map(\.budget) == [budget("Travel", "800.00", .usd, warnAt: 70)])
    }

    @Test func theLastChangeWins() async throws {
        let phone = try launch()
        server.change("Dining", limit: "10.00")
        await phone.sync.sync()
        server.fail(.notConnectedToInternet)
        try await phone.budgets.set(budget("Dining", "30.00"), for: "Dining")
        server.change("Dining", limit: "20.00")
        server.fail(nil)
        await phone.sync.sync()
        #expect(server.entry("Dining")?.limit == "30.00")
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "30.00"), state: .synced)])
    }

    @Test func aServerThatStartedAgainGetsTheUnsentChangeOnly() async throws {
        let phone = try launch()
        for category in ["Dining", "Health"] { try await phone.budgets.set(budget(category), for: category) }
        await phone.sync.sync()
        server.restart()
        try await phone.budgets.set(budget("Health", "5.00"), for: "Health")
        await phone.sync.sync()
        #expect(try await phone.budgets.all().map(\.budget) == [budget("Health", "5.00")])
        #expect(server.entry("Health")?.version == 1)
    }

    @Test func aRefusedChangeIsMarkedAndCanBeDropped() async throws {
        let phone = try launch()
        server.change("Dining", limit: "10.00")
        await phone.sync.sync()
        server.refuse(with: 400)
        try await phone.budgets.set(budget("Dining", "77.00"), for: "Dining")
        await phone.sync.sync()
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "77.00"), state: .refused)])
        try await phone.budgets.dropUnsent(for: "Dining")
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "10.00"), state: .synced)])
    }

    @Test func aNewChangeAfterARefusedOneIsSent() async throws {
        let phone = try launch()
        server.refuse(with: 400)
        try await phone.budgets.set(budget("Dining", "77.00"), for: "Dining")
        await phone.sync.sync()
        server.refuse(with: nil)
        try await phone.budgets.set(budget("Dining", "50.00"), for: "Dining")
        await phone.sync.sync()
        #expect(server.entry("Dining")?.limit == "50.00")
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "50.00"), state: .synced)])
    }

    @Test func aRefusedRemovalShowsTheBudgetAndCanBeDropped() async throws {
        let phone = try launch()
        server.change("Dining", limit: "10.00")
        await phone.sync.sync()
        server.refuse(with: 400)
        try await phone.budgets.set(nil, for: "Dining")
        await phone.sync.sync()
        #expect(try await phone.budgets.all() == [SavedBudget(budget: budget("Dining", "10.00"), state: .refused)])
        try await phone.budgets.dropUnsent(for: "Dining")
        #expect(try await phone.budgets.all().map(\.state) == [.synced])
    }

    /// Its version is known, so the person can still set one of their own.
    @Test func aBudgetThatCannotBeReadCanBeReplaced() async throws {
        let phone = try launch()
        server.change("Dining", limit: "10.00", currency: "GBP")
        await phone.sync.sync()
        try await phone.budgets.set(budget("Dining", "12.00"), for: "Dining")
        await phone.sync.sync()
        #expect(server.entry("Dining")?.limit == "12.00")
        #expect(try await phone.budgets.all().map(\.state) == [.synced])
    }

    /// Better no budget than one with a wrong limit.
    @Test(arguments: [("12,50", "EUR"), ("10.00", "GBP"), ("0.00", "EUR"), ("-5.00", "EUR")])
    func aBudgetThatCannotBeReadIsLeftOut(limit: String, currency: String) async throws {
        let phone = try launch()
        server.change("Dining", limit: limit, currency: currency)
        server.change("Health", limit: "10.00")
        await phone.sync.sync()
        #expect(try await phone.budgets.all().map(\.budget.category) == ["Health"])
    }

    @Test func aDamagedFileIsReadAgainFromTheServer() async throws {
        server.change("Health", limit: "10.00")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not a database".utf8).write(to: folder.appending(path: "budgets.store"))
        let phone = try launch()
        await phone.sync.sync()
        #expect(try await phone.budgets.all().map(\.budget) == [budget("Health", "10.00")])
    }
}
