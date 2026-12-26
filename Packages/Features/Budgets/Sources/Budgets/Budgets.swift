import Core
import DesignSystem
import Foundation
import MonetaNetworking
import Sync
import SwiftUI

/// A transaction as the app hands it to this feature.
public struct BudgetSpending: Sendable {
    public struct Item: Sendable {
        let category: String
        let bookedAt: Date
        let amount: Money

        public init(category: String, bookedAt: Date, amount: Money) {
            self.category = category
            self.bookedAt = bookedAt
            self.amount = amount
        }
    }

    let items: [Item]
    public let isComplete: Bool
    let isStale: Bool

    /// - Parameters:
    ///   - isComplete: False when more may have been spent than the items say.
    ///   - isStale: True when the items are saved ones because the bank could not be reached.
    public init(items: [Item], isComplete: Bool, isStale: Bool) {
        self.items = items
        self.isComplete = isComplete
        self.isStale = isStale
    }
}

/// What this feature asks the app for, so that it depends on no other feature.
public struct BudgetSources: Sendable {
    let spending: @Sendable (Date) async throws -> BudgetSpending
    let convert: @Sendable (Money, Currency) -> Money?
    let categoryName: @Sendable (String, Locale) -> String
    /// The language of the app, for text in a notification.
    let locale: @MainActor @Sendable () -> Locale

    public init(
        spending: @escaping @Sendable (Date) async throws -> BudgetSpending,
        convert: @escaping @Sendable (Money, Currency) -> Money?,
        categoryName: @escaping @Sendable (String, Locale) -> String,
        locale: @escaping @MainActor @Sendable () -> Locale
    ) {
        self.spending = spending
        self.convert = convert
        self.categoryName = categoryName
        self.locale = locale
    }
}

/// A budget as other features may see it.
public struct BudgetSummary: Equatable, Sendable {
    public let category: String
    public let limit: Money
    public let warnAt: Int
}

/// How much of a budget was used in a month.
public struct BudgetUse: Sendable {
    public let category: String
    public let limit: Money
    public let spent: Money
    public let percent: Int
    /// Past the percentage at which the person wants to be told.
    public let isNear: Bool
    public let isReached: Bool
}

/// The budgets of a month. Amounts in other currencies are converted with the demo rates.
public struct BudgetUses: Sendable {
    public let items: [BudgetUse]
    /// True when the bank could not be reached and the transactions are the saved ones.
    public let isStale: Bool
}

/// Every budget, for the export of a person's data.
public struct BudgetList: Sendable {
    public let budgets: [BudgetSummary]
    /// False when the bank has a budget that this app does not understand, or was never reached.
    public let isComplete: Bool
    /// True when the bank could not be asked and these are the saved ones.
    public let isStale: Bool
}

/// The public entry point of the Budgets feature. One instance serves one signed-in person.
@MainActor
public final class BudgetsModule {
    private let repository: SyncedBudgetsRepository
    private let memory: AlertFile
    private let center: any AlertCenter
    private let check: CheckAlertsUseCase
    private let load: LoadBudgetsUseCase
    private let participant: BudgetParticipant
    private let sync: SyncEngine
    let budgets: BudgetsViewModel
    private let alerts: AlertsViewModel
    private let words: BudgetWords
    private let locale: @MainActor @Sendable () -> Locale

    /// - Parameters:
    ///   - folder: Where the person's budgets and alert choices are saved. Nil keeps them in memory only.
    ///   - sync: Sends the changes. Its file is deleted with the engine, not here.
    public convenience init(client: APIClient, folder: URL?, sync: SyncEngine, sources: BudgetSources) {
        self.init(client: client, folder: folder, sync: sync, sources: sources, center: SystemAlertCenter())
    }

    init(client: APIClient, folder: URL?, sync: SyncEngine, sources: BudgetSources, center: any AlertCenter) {
        let url = folder?.appending(path: "budgets.store")
        let store = Task.detached { try? BudgetStore.open(url: url) }
        let participant = BudgetParticipant(client: client, store: store)
        sync.register(participant)
        self.participant = participant
        let repository = SyncedBudgetsRepository(store: store, sync: sync, participant: participant)
        let memory = AlertFile(url: folder?.appending(path: "budget-alerts.json"))
        let load = LoadBudgetsUseCase(repository: repository, spending: { date in
            let spending = try await sources.spending(date)
            let entries = spending.items.map {
                BudgetEntry(category: $0.category, bookedAt: $0.bookedAt, amount: $0.amount)
            }
            return SpendingHistory(entries: entries, isComplete: spending.isComplete, isStale: spending.isStale)
        }, convert: sources.convert)
        let words = BudgetWords(categoryName: sources.categoryName)
        let check = CheckAlertsUseCase(load: load, memory: memory, center: center) { alert, progress in
            words.alert(alert, progress, locale: sources.locale())
        }
        self.repository = repository
        self.sync = sync
        self.memory = memory
        self.center = center
        self.check = check
        self.load = load
        self.words = words
        locale = sources.locale
        budgets = BudgetsViewModel(load: load, dropRefused: DropRefusedBudgetUseCase(repository: repository)) {
            await sync.statuses(of: BudgetParticipant.name)
        }
        alerts = AlertsViewModel(manage: ManageAlertsUseCase(memory: memory, center: center)) {
            await Self.run(check.execute)
        }
    }

    /// The row on Home that opens the list.
    ///
    /// - Parameter fullest: The budget to name in it. Nil when there is none, or when it is not known.
    public func makeEntry(fullest: BudgetUse?, onOpen: @escaping () -> Void) -> some View {
        BudgetsEntry(fullest: fullest, onOpen: onOpen).environment(\.budgetWords, words)
    }

    /// `onSelect` gets the category of the tapped budget.
    public func makeList(
        onSelect: @escaping (String) -> Void, onAlertSettings: @escaping () -> Void
    ) -> some View {
        BudgetsView(
            viewModel: budgets, alerts: alerts, makeEditor: makeEditor, onSelect: onSelect,
            onAlertSettings: onAlertSettings, onChange: refresh, onPull: pullDown
        )
        .environment(\.budgetWords, words)
    }

    /// `onTransactions` shows what the money was spent on, since the start of the month that it gets.
    public func makeDetail(category: String, onTransactions: @escaping (Date) -> Void) -> some View {
        BudgetDetailView(
            category: category, viewModel: budgets, alerts: alerts, makeEditor: makeEditor,
            onTransactions: onTransactions, onChange: refresh, onPull: pullDown
        )
        .environment(\.budgetWords, words)
    }

    public func makeAlertSettings() -> some View {
        AlertSettingsView(viewModel: alerts)
    }

    /// Tells the person what is new about their budgets. Call it when transactions may have changed.
    public func checkAlerts() async { await Self.run(check.execute) }

    /// Whether a check in the background could tell the person something.
    public func wantsBackgroundChecks() async -> Bool {
        guard await center.permission() == .allowed else { return false }
        return await (try? repository.all().isEmpty) == false
    }

    /// What was spent in the month of `date`, compared with the limits of today. Nil when a transaction is missing.
    public func use(inMonthOf date: Date) async throws -> BudgetUses? {
        let overview = try await load.execute(in: date)
        guard overview.isComplete else { return nil }
        let items = overview.items.map {
            BudgetUse(
                category: $0.budget.category, limit: $0.budget.limit, spent: $0.spent, percent: $0.percent,
                isNear: $0.level != .fine, isReached: $0.level == .reached
            )
        }
        return BudgetUses(items: items, isStale: overview.isStale)
    }

    /// Asks the bank first. Changes that are not sent yet are in it too.
    public func list() async throws -> BudgetList {
        let isStale = await (try? participant.pull()) == nil
        guard let store = await repository.store.value else { throw AppError.unknown }
        let copies = try await store.all()
        return BudgetList(
            budgets: try await repository.all().map {
                BudgetSummary(category: $0.budget.category, limit: $0.budget.limit, warnAt: $0.budget.warnAt)
            },
            isComplete: try await store.wasRead() && copies.allSatisfy(\.isReadable), isStale: isStale
        )
    }

    /// Removes what this feature saved, before the person's folder is deleted. See also `removeAllAlerts()`.
    public func erase() async {
        check.close()
        await check.finish()
        await memory.erase()
        try? await repository.store.value?.erase()
    }

    /// The session ended. Nothing is told until `reopen()`, and then what is still true is told again.
    public func close() {
        check.close()
        Task { await check.forget() }
    }

    /// The same person signed in again.
    public func reopen() { check.reopen() }

    /// Takes back every notification of the app, which are all about budgets. It needs nobody to be signed in: on the lock
    /// screen a person can log out before their features exist.
    public nonisolated static func removeAllAlerts() { SystemAlertCenter().removeAll() }

    private func makeEditor(_ budget: Budget?) -> BudgetEditorViewModel {
        BudgetEditorViewModel(
            budget: budget, categories: budgets.freeCategories, locale: locale(),
            save: SaveBudgetUseCase(repository: repository), remove: RemoveBudgetUseCase(repository: repository)
        )
    }

    /// What the person pulled down for: everything that the bank has now, and what waits here is sent.
    func pullDown() async {
        await sync.sync()
        await refresh()
    }

    private func refresh() async {
        await budgets.load()
        await checkAlerts()
    }

    private static func run(_ check: () async throws -> Void) async {
        do {
            try await check()
        } catch is CancellationError {
            return
        } catch {
            // Tried again the next time the app is opened.
            let code = (error as? AppError ?? .unknown).code
            AppLogger.make(category: "budgets").error("The budgets could not be checked: \(code, privacy: .public)")
        }
    }
}
