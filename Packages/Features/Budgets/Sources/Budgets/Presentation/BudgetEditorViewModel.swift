import Core
import Foundation
import Observation

@MainActor
@Observable
final class BudgetEditorViewModel {
    var category: String
    var limitText: String { didSet { issue = nil } }
    var currency: Currency
    var warnAt: Int
    private(set) var issue: BudgetRules.LimitIssue?
    /// The phone could not store the change.
    private(set) var failed = false
    private(set) var failedAttempts = 0
    private(set) var isBusy = false
    let isNew: Bool
    let categories: [String]

    private let saveBudget: SaveBudgetUseCase
    private let removeBudget: RemoveBudgetUseCase

    /// - Parameters:
    ///   - budget: Nil makes a new one for one of `categories`.
    ///   - locale: How the limit is written, as everywhere else on the screen.
    init(
        budget: Budget?, categories: [String], locale: Locale, save: SaveBudgetUseCase, remove: RemoveBudgetUseCase
    ) {
        isNew = budget == nil
        self.categories = budget.map { [$0.category] } ?? categories
        category = budget?.category ?? categories.first ?? ""
        limitText = budget.map { Self.plain($0.limit, locale) } ?? ""
        currency = budget?.limit.currency ?? .eur
        warnAt = budget?.warnAt ?? BudgetRules.usualWarning
        saveBudget = save
        removeBudget = remove
    }

    /// True when it is saved on the phone. The sync sends it.
    func save() async -> Bool {
        await run {
            try await saveBudget.execute(category: category, limitText: limitText, currency: currency, warnAt: warnAt)
        }
    }

    func remove() async -> Bool {
        await run { try await removeBudget.execute(category) }
    }

    private func run(_ work: () async throws -> Void) async -> Bool {
        guard !isBusy else { return false }
        (isBusy, failed, issue) = (true, false, nil)
        defer { isBusy = false }
        do {
            try await work()
            return true
        } catch let error as BudgetRules.LimitIssue {
            issue = error
        } catch {
            failed = true
        }
        failedAttempts += 1
        return false
    }

    /// Without separators and symbol, as it is typed.
    private static func plain(_ money: Money, _ locale: Locale) -> String {
        let hasCents = (money.minorUnits ?? 1) % 100 != 0
        return money.amount.formatted(
            .number.locale(locale).grouping(.never).precision(.fractionLength(hasCents ? 2 : 0))
        )
    }
}
