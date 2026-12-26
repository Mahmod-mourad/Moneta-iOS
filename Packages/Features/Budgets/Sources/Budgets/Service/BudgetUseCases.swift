import Core
import Foundation

/// Every budget with what was spent on it this month.
struct LoadBudgetsUseCase: Sendable {
    let repository: any BudgetsRepository
    let spending: SpendingSource
    let convert: CurrencyConverter
    var now: @Sendable () -> Date = { Date() }
    var calendar: @Sendable () -> Calendar = { .current }

    /// - Parameter date: A day of the month. Nil is today. The limits are always the ones of today.
    func execute(in date: Date? = nil) async throws -> BudgetOverview {
        let month = BudgetMonth(containing: date ?? now(), calendar: calendar())
        var saved = try await repository.all()
        if saved.isEmpty {
            // "You have no budgets" is only said when the bank said so.
            try await repository.readForTheFirstTime()
            saved = try await repository.all()
        }
        let misses = try await repository.missesUnreadable()
        let budgets = saved.map(\.budget)
        // Nobody waits for transactions that nothing is compared with.
        guard !budgets.isEmpty else {
            return BudgetOverview(
                month: month, items: [], isComplete: true, isStale: false, missesABudget: misses
            )
        }
        let history = try await spending(month.start)
        let (items, isConverted) = BudgetCalculator.progress(
            of: budgets, entries: history.entries, in: month, convert: convert
        )
        return BudgetOverview(
            month: month, items: items, isComplete: history.isComplete && isConverted, isStale: history.isStale,
            missesABudget: misses,
            states: Dictionary(uniqueKeysWithValues: saved.map { ($0.budget.category, $0.state) })
        )
    }

    /// The categories that have a budget on this phone. Nil when they cannot be read.
    func savedCategories() async -> Set<String>? {
        await (try? repository.all()).map { Set($0.map(\.budget.category)) }
    }
}

/// Creates a budget or changes the one of its category.
struct SaveBudgetUseCase: Sendable {
    let repository: any BudgetsRepository

    func execute(category: String, limitText: String, currency: Currency, warnAt: Int) async throws {
        guard BudgetRules.categories.contains(category), BudgetRules.allowedWarnings.contains(warnAt)
        else { throw AppError.validation(field: "category") }
        let limit = try BudgetRules.limit(from: limitText, in: currency)
        try await repository.set(Budget(category: category, limit: limit, warnAt: warnAt), for: category)
    }
}

struct RemoveBudgetUseCase: Sendable {
    let repository: any BudgetsRepository

    func execute(_ category: String) async throws {
        try await repository.set(nil, for: category)
    }
}

/// After the server refused a change: back to what it has.
struct DropRefusedBudgetUseCase: Sendable {
    let repository: any BudgetsRepository

    func execute(_ category: String) async throws {
        try await repository.dropUnsent(for: category)
    }
}
