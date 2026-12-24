import Foundation

/// Everything the screen shows for one period.
struct ReportSet: Equatable, Sendable {
    let period: ReportPeriod
    /// The transactions of the period in every currency, also transfers. The table is made from the same rows as the
    /// reports, so that the two always agree. Empty when one is missing: a table without it would look whole.
    let entries: [ReportEntry]
    /// One for each currency. Empty when nothing happened in the period or the months before.
    let reports: [Report]
    /// Of a month. Nil for other periods, and when what was spent is not known.
    let budgets: [ReportBudget]?
    let isComplete: Bool
    let isStale: Bool
}

/// Builds reports away from the main thread and keeps them until the data changes.
///
/// Going back to a period that was shown before costs nothing, and the transactions are read again only when a period
/// reaches further back than the ones that are here.
actor LoadReportUseCase {
    /// The day belongs to it, because a period that is going on ends today.
    private struct Key: Hashable {
        let period: ReportPeriod
        let today: Date
    }

    private let rows: ReportRowsSource
    private let budgets: ReportBudgetsSource
    private var loaded: (since: Date, rows: ReportRows)?
    private var finished: [Key: ReportSet] = [:]
    /// Goes up when the data changes, so that an answer that was on its way is not kept.
    private var generation = 0
    /// Goes up when newer rows arrive, so that a period that waited for its budgets is not kept with the old ones.
    private var reads = 0
    /// Questions for rows are numbered, because the answer to an older one can come last.
    private var asked = 0
    private var newestAnswer = 0

    init(rows: @escaping ReportRowsSource, budgets: @escaping ReportBudgetsSource) {
        self.rows = rows
        self.budgets = budgets
    }

    func execute(_ period: ReportPeriod, now: Date, calendar: Calendar) async throws -> ReportSet {
        let key = Key(period: period, today: calendar.startOfDay(for: now))
        if let known = finished[key] { return known }
        let started = generation
        let scope = ReportScope(period: period, now: now, calendar: calendar)
        let history = try await history(since: scope.historyStart)
        let read = reads
        let limits = period.length == .month && history.isComplete ? try? await budgets(period.start) : nil
        try Task.checkCancellation()
        let result = ReportSet(
            period: period,
            entries: history.isComplete ? history.entries.filter { period.contains($0.bookedAt) } : [],
            // A total that is known to be too small is not worth showing.
            reports: history.isComplete ? ReportBuilder.reports(for: scope, entries: history.entries) : [],
            budgets: limits?.items, isComplete: history.isComplete,
            isStale: history.isStale || limits?.isStale == true
        )
        if started == generation, read == reads { finished[key] = result }
        return result
    }

    func invalidate() {
        generation += 1
        loaded = nil
        finished = [:]
    }

    private func history(since start: Date) async throws -> ReportRows {
        while true {
            if let loaded, loaded.since <= start { return loaded.rows }
            let started = generation
            asked += 1
            let mine = asked
            let new = try await rows(start)
            guard started == generation else { return new }
            // Newer rows are here already. They are used, or asked for again when they do not go back far enough.
            guard mine > newestAnswer else { continue }
            newestAnswer = mine
            loaded = (start, new)
            reads += 1
            // They may have a payment that the finished reports do not have yet.
            finished = [:]
            return new
        }
    }
}
