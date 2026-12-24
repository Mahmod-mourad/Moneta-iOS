import Core
import Foundation
import SwiftUI

/// Text that needs more than a key: names that come from the app, and notifications, which are written outside a view.
struct BudgetWords: Sendable {
    /// The name of a server category in a language.
    let categoryName: @Sendable (String, Locale) -> String

    func alert(_ alert: BudgetAlert, _ progress: BudgetProgress?, locale: Locale) -> AlertMessage {
        let bundle = Bundle.module.localizedBundle(for: locale)
        let title = bundle.localizedString(forKey: "budgets.alert.title %@", value: nil, table: nil)
        let month = BudgetMonth.name(of: alert.month, locale: locale)
        let body: String
        switch alert.kind {
        case .near:
            let percent = (progress?.percent ?? 0).formatted(.percent.locale(locale))
            let format = bundle.localizedString(forKey: "budgets.alert.near %@ %@", value: nil, table: nil)
            body = String(format: format, percent, month)
        case .reached:
            let format = bundle.localizedString(forKey: "budgets.alert.reached %@", value: nil, table: nil)
            body = String(format: format, month)
        }
        return AlertMessage(
            id: alert.id, title: String(format: title, categoryName(alert.category, locale)), body: body,
            category: alert.category
        )
    }
}

extension EnvironmentValues {
    @Entry var budgetWords = BudgetWords { category, _ in category }
}
