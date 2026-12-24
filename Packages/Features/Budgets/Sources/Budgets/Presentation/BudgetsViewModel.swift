import Core
import Observation
import Sync

/// The budgets of this month, for the list and for one budget.
@MainActor
@Observable
final class BudgetsViewModel {
    private(set) var overview: BudgetOverview?
    /// Set when the last load failed. What was there before stays on screen.
    private(set) var failure: AppError?
    private(set) var dropFailed = false
    private(set) var failedDrops = 0

    private let loadBudgets: LoadBudgetsUseCase
    private let dropRefused: DropRefusedBudgetUseCase
    private let syncStatuses: @Sendable () async -> AsyncStream<SyncStatus>
    private var generation = 0

    init(
        load: LoadBudgetsUseCase, dropRefused: DropRefusedBudgetUseCase,
        syncStatuses: @escaping @Sendable () async -> AsyncStream<SyncStatus>
    ) {
        loadBudgets = load
        self.dropRefused = dropRefused
        self.syncStatuses = syncStatuses
    }

    /// What a new budget can be made for.
    var freeCategories: [String] {
        BudgetRules.categories.filter { overview?[$0] == nil }
    }

    func load() async {
        generation += 1
        let current = generation
        do {
            let latest = try await loadBudgets.execute()
            // A slow answer must not replace a newer one.
            if current == generation { (overview, failure) = (latest, nil) }
        } catch is CancellationError {
            return
        } catch {
            if current == generation { failure = error as? AppError ?? .unknown }
        }
    }

    func dropChange(of category: String) async {
        dropFailed = false
        do {
            try await dropRefused.execute(category)
        } catch {
            dropFailed = true
            failedDrops += 1
        }
        await load()
    }

    /// Loads again when a change was sent or came in. Runs until its task is cancelled.
    func watchSync() async {
        var before = SyncStatus()
        for await status in await syncStatuses() {
            let counts = (status.pending, status.needsAttention) != (before.pending, before.needsAttention)
            if counts || (before.phase == .syncing && status.phase == .idle) { await load() }
            before = status
        }
    }
}
