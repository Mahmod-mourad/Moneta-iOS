import Foundation

/// What the app hands over about the transactions since a date.
struct ReportRows: Sendable {
    let entries: [ReportEntry]
    /// False when a total over them would be too small.
    let isComplete: Bool
    /// True when the bank could not be reached and these are the saved ones.
    let isStale: Bool
}

typealias ReportRowsSource = @Sendable (Date) async throws -> ReportRows
/// The budgets in the month of a date. Nil when what was spent on them is not known.
typealias ReportBudgetsSource = @Sendable (Date) async throws -> [ReportBudget]?
