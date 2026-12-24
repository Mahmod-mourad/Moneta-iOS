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

    /// Waits for a check that is going on, and then does its own: that one may have read older transactions.
    func execute() async throws { try await enqueue(settingsChanged: false) }

    /// Also decides again about the alerts that wait for the end of the quiet hours.
    func executeAfterNewSettings() async throws { try await enqueue(settingsChanged: true) }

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

    private func enqueue(settingsChanged: Bool) async throws {
        let before = running
        let task = Task {
            _ = await before?.result
            try await check(settingsChanged: settingsChanged)
        }
        running = task
        try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    private func check(settingsChanged: Bool) async throws {
        // Without permission nothing is remembered as given, so what is true then is told once it is there.
        guard !isClosed, await center.permission() == .allowed else { return }
        let overview = try await load.execute()
        let settings = await memory.settings()
        // A missing refund would give a false alarm, and a missing payment would take a true one back. Saved rows may
        // miss both.
        let isTrusted = overview.isComplete && !overview.isStale
        if settingsChanged { try await takeBackWaiting(isTrusted ? overview.month : nil, settings) }
        guard isTrusted else { return }
        let plan = AlertRules.plan(
            for: overview, known: await memory.known(), settings: settings, waiting: await center.waiting()
        )
        try checkOpen()
        await center.remove(plan.remove.map(\.id))
        // Remembered first. If the app is stopped in between, one alert is lost, which is better than one every time.
        try await memory.remember(plan.known)
        let date = settings.quietHours.delivery(at: load.now(), calendar: load.calendar())
        for (index, alert) in plan.post.enumerated() {
            do {
                try checkOpen()
                try await center.post(await write(alert, overview[alert.category]), at: date)
            } catch {
                try? await memory.remember(plan.known.subtracting(plan.post[index...]))
                throw error
            }
            // Closed while the system was taking it.
            if isClosed { await center.remove([alert.id]) }
        }
    }

    /// Forgets the waiting alerts that are not wanted any more, and those of `month`, so that they are given again as the
    /// person wants it now. Without a month nothing could be given again, so the others stay as they are.
    private func takeBackWaiting(_ month: BudgetMonth?, _ settings: AlertSettings) async throws {
        let known = await memory.known()
        let waiting = await center.waiting()
        let back = known.filter { waiting.contains($0.id) && ($0.month == month?.key || !settings.wants($0.kind)) }
        guard !back.isEmpty else { return }
        try checkOpen()
        await center.remove(back.map(\.id))
        // Only these. A weaker one that was told in the afternoon stays told.
        try await memory.remember(known.subtracting(back))
    }

    private func checkOpen() throws {
        try Task.checkCancellation()
        if isClosed { throw CancellationError() }
    }
}
