import Core
import Foundation
import Synchronization

/// The words of an alert in the language of the app. No amounts: anyone can read a locked screen.
typealias AlertWriter = @MainActor @Sendable (BudgetAlert, BudgetProgress?) -> AlertMessage

/// Compares the budgets with what the person was told before and gives what is new.
///
/// An actor, so that two checks at the same time cannot give the same alert twice.
actor CheckAlertsUseCase {
    private let load: LoadBudgetsUseCase
    private let memory: any AlertMemory
    private let center: any AlertCenter
    private let write: AlertWriter
    private var running: Task<Void, any Error>?
    /// Readable without waiting for the actor, so that closing works at once.
    private nonisolated let closed = Mutex(false)
    private nonisolated var isClosed: Bool { closed.withLock { $0 } }

    init(load: LoadBudgetsUseCase, memory: any AlertMemory, center: any AlertCenter, write: @escaping AlertWriter) {
        self.load = load
        self.memory = memory
        self.center = center
        self.write = write
    }

    /// Waits for a check that is going on, and then does its own: that one may have read older transactions or choices.
    func execute() async throws {
        let before = running
        let task = Task {
            _ = await before?.result
            try await check()
        }
        running = task
        try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    /// Nothing is given from now on, until `reopen()`.
    nonisolated func close() { closed.withLock { $0 = true } }

    nonisolated func reopen() { closed.withLock { $0 = false } }

    /// Waits for the check that is going on when it was closed.
    func finish() async {
        running?.cancel()
        _ = await running?.result
    }

    /// What was given is not there any more, so what is still true then is told again.
    func forget() async {
        await finish()
        try? await memory.remember([])
    }

    private func check() async throws {
        // Without permission nothing is remembered as given, so what is true then is told once it is there.
        guard !isClosed, await center.permission() == .allowed else { return }
        try await settleWaiting()
        let overview = try await load.execute()
        // A missing refund would give a false alarm, and a missing payment would take a true one back. Saved rows may
        // miss both.
        guard overview.isComplete, !overview.isStale else { return }
        // Asked again, because reading the transactions can take a while.
        let settings = await memory.settings()
        let waiting = await center.waiting()
        let plan = AlertRules.plan(
            for: overview, known: await memory.known(), settings: settings, waiting: Set(waiting.keys)
        )
        try checkOpen()
        await center.remove(plan.remove.map(\.id))
        // Remembered first. If the app is stopped in between, one alert is lost, which is better than one every time.
        try await memory.remember(plan.known)
        let now = load.now()
        let date = settings.quietHours.delivery(at: now, calendar: load.calendar())
        try await give(plan.post, of: overview, at: date, known: plan.known)
        guard date == nil else { return }
        // The quiet hours are over sooner than planned, so what still waits is told now. It keeps its words: an alert of
        // last month is not about the numbers of this one.
        for alert in plan.known.subtracting(plan.post) {
            if let planned = waiting[alert.id], planned > now { try await move(alert, to: now) }
        }
    }

    private func give(
        _ alerts: [BudgetAlert], of overview: BudgetOverview, at date: Date?, known: Set<BudgetAlert>
    ) async throws {
        for (index, alert) in alerts.enumerated() {
            do {
                try checkOpen()
                try await center.post(await write(alert, overview[alert.category]), at: date)
            } catch {
                try? await memory.remember(known.subtracting(alerts[index...]))
                throw error
            }
            // Closed while the system was taking it.
            if isClosed { await center.remove([alert.id]) }
        }
    }

    /// The alerts that wait for the end of the quiet hours follow what the person wants now. This needs no transactions,
    /// so it also works offline, and after the app was closed right after a new choice.
    private func settleWaiting() async throws {
        let waiting = await center.waiting()
        let known = await memory.known()
        let held = known.filter { waiting[$0.id] != nil }
        guard !held.isEmpty else { return }
        let settings = await memory.settings()
        // Nil when the budgets cannot be read. Then none of them counts as removed.
        let budgets = await load.savedCategories()
        let back = held.filter { !settings.wants($0.kind) || budgets?.contains($0.category) == false }
        if !back.isEmpty {
            try checkOpen()
            await center.remove(back.map(\.id))
            // Only these. A weaker one that was told in the afternoon stays told.
            try await memory.remember(known.subtracting(back))
        }
        let (now, calendar) = (load.now(), load.calendar())
        for alert in held.subtracting(back) {
            guard let planned = waiting[alert.id] else { continue }
            // It is not quiet now: it keeps its time, unless that is in the new quiet hours. Once the transactions show
            // that it is still true, it is told at once.
            let date = settings.quietHours.delivery(at: now, calendar: calendar)
                ?? settings.quietHours.delivery(at: max(planned, now), calendar: calendar)
            if let date, date != planned { try await move(alert, to: date) }
        }
    }

    /// It stays known: if this fails, the system still has it at the old time.
    private func move(_ alert: BudgetAlert, to date: Date) async throws {
        try checkOpen()
        try await center.move(alert.id, to: date)
        if isClosed { await center.remove([alert.id]) }
    }

    private func checkOpen() throws {
        try Task.checkCancellation()
        if isClosed { throw CancellationError() }
    }
}
