import Core
import DesignSystem
import Foundation
import SwiftUI

/// A transaction as the app hands it to this feature.
public struct ReportTransaction: Sendable {
    let entry: ReportEntry

    public init(id: String, bookedAt: Date, merchant: String, category: String, amount: Money) {
        entry = ReportEntry(id: id, bookedAt: bookedAt, merchant: merchant, category: category, amount: amount)
    }
}

public struct ReportHistory: Sendable {
    let transactions: [ReportTransaction]
    public let isComplete: Bool
    public let isStale: Bool

    /// - Parameters:
    ///   - isComplete: False when a total over the transactions would be too small.
    ///   - isStale: True when they are saved ones because the bank could not be reached.
    public init(transactions: [ReportTransaction], isComplete: Bool, isStale: Bool) {
        self.transactions = transactions
        self.isComplete = isComplete
        self.isStale = isStale
    }
}

/// The budgets of a month, and whether the bank could be asked about them.
public struct ReportBudgets: Sendable {
    let items: [ReportBudget]
    let isStale: Bool

    public init(items: [ReportBudget], isStale: Bool) {
        self.items = items
        self.isStale = isStale
    }
}

/// What this feature asks the app for, so that it depends on no other feature.
public struct ReportSources: Sendable {
    let history: @Sendable (Date) async throws -> ReportHistory
    let budgets: @Sendable (Date) async throws -> ReportBudgets?
    let categoryName: @Sendable (String, Locale) -> String

    /// - Parameters:
    ///   - history: Every transaction since a date.
    ///   - budgets: The budgets in the month of a date. Nil when what was spent on them is not known.
    public init(
        history: @escaping @Sendable (Date) async throws -> ReportHistory,
        budgets: @escaping @Sendable (Date) async throws -> ReportBudgets?,
        categoryName: @escaping @Sendable (String, Locale) -> String
    ) {
        self.history = history
        self.budgets = budgets
        self.categoryName = categoryName
    }
}

/// The public entry point of the Reports feature. One instance serves one signed-in person.
@MainActor
public final class ReportsModule {
    private let reports: ReportsViewModel
    private let export: ReportExportViewModel
    private let categoryName: @Sendable (String, Locale) -> String

    public init(sources: ReportSources) {
        let load = LoadReportUseCase(rows: { date in
            let history = try await sources.history(date)
            return ReportRows(
                entries: history.transactions.map(\.entry), isComplete: history.isComplete, isStale: history.isStale
            )
        }, budgets: sources.budgets)
        reports = ReportsViewModel(load: load)
        export = ReportExportViewModel(export: ExportReportUseCase(draw: ReportPDF.data))
        categoryName = sources.categoryName
    }

    /// The row on Home that opens the screen.
    ///
    /// - Parameter spent: This month. Nil when it is not known.
    public func makeEntry(spent: Money?, onOpen: @escaping () -> Void) -> some View {
        DSLinkRow(
            Text("reports.title", bundle: .module),
            detail: spent.map { _ in Text("reports.entry.spent", bundle: .module) },
            systemImage: "chart.bar", action: onOpen
        ) {
            if let spent { AmountLabel(spent) }
        }
        .accessibilityIdentifier("reports.entry")
    }

    /// It reads the transactions again each time it is opened or the app comes back.
    public func makeScreen() -> some View {
        ReportsView(viewModel: reports, export: export, categoryName: categoryName)
    }

    /// What was spent in one currency, with the same rules as a report. For the widgets, which have room for one number.
    ///
    /// - Parameter convert: To that currency. Nil when there is no rate.
    /// - Returns: The sum, and whether another currency is in it. Nil when a transaction is missing or cannot be converted, because the total would be too small.
    public static func spending(
        in period: DateInterval, of history: ReportHistory, convert: (Money) -> Money?
    ) -> (amount: Money, isConverted: Bool)? {
        guard history.isComplete else { return nil }
        var (total, isConverted) = (Money(amount: 0, currency: .eur), false)
        for entry in history.transactions.map(\.entry) where EntryKind(entry) == .spending {
            guard period.start <= entry.bookedAt, entry.bookedAt < period.end else { continue }
            guard let amount = convert(entry.amount), let sum = total.adding(amount.negated) else { return nil }
            total = sum
            isConverted = isConverted || entry.amount.currency != total.currency
        }
        return (total.rounded(), isConverted)
    }

    /// Stops an export that is running and removes its files.
    public func erase() { export.discard() }

    /// Removes files that were left when the app was stopped. Needs nobody signed in.
    public static func removeExportFiles() { TemporaryFiles(name: "MonetaReport").removeAll() }
}
