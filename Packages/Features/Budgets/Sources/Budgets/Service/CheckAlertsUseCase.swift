import Core
import Foundation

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
    private var isStopped = false

    init(load: LoadBudgetsUseCase, memory: any AlertMemory, center: any AlertCenter, write: @escaping AlertWriter) {
        self.load = load
        self.memory = memory
        self.center = center
        self.write = write
    }

    /// Waits for a check that is going on, and then does its own: that one may have read older transactions.
    func execute() async throws {
        let before = running
        let task = Task {
            _ = await before?.result
            try await check()
        }
        running = task
        try await withTaskCancellationHandler { try await task.value } onCancel: { task.cancel() }
    }

    /// For a log out: takes back everything that was given and gives nothing more.
    func stop() async {
        isStopped = true
        running?.cancel()
        _ = await running?.result
        await center.remove(await memory.known().map(\.id))
    }

    private func check() async throws {
        // Without permission nothing is remembered as given, so what is true then is told once it is there.
        guard !isStopped, await center.permission() == .allowed else { return }
        let overview = try await load.execute()
        // A missing refund would give a false alarm, and a missing payment would take a true one back.
        guard overview.isComplete else { return }
        let settings = await memory.settings()
        let plan = AlertRules.plan(for: overview, known: await memory.known(), settings: settings)
        try Task.checkCancellation()
        guard !isStopped else { return }
        await center.remove(plan.remove.map(\.id))
        // Remembered first. If the app is stopped in between, one alert is lost, which is better than one every time.
        try await memory.remember(plan.known)
        let date = settings.quietHours.delivery(at: load.now(), calendar: load.calendar())
        for alert in plan.post {
            try await center.post(await write(alert, overview[alert.category]), at: date)
        }
    }
}
