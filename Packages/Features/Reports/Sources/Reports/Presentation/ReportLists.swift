import DesignSystem
import SwiftUI

/// The shops with the most spending.
struct ShopsCard: View {
    let report: Report
    let text: ReportText

    var body: some View {
        ReportCard(
            title: text("reports.shops"), isEmpty: report.merchants.isEmpty,
            emptyMessage: text("reports.categories.empty")
        ) {
            ForEach(report.merchants) { shop in
                AdaptiveRow {
                    Text(verbatim: shop.name).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                } value: {
                    AmountLabel(shop.amount)
                }
            }
        }
    }
}

/// What was used of each budget in this month, with the limits as they are today.
struct ReportBudgetsCard: View {
    /// Nil when it is not known.
    let budgets: [ReportBudget]?
    let text: ReportText

    var body: some View {
        ReportCard(
            title: text("reports.budgets"), isEmpty: budgets?.isEmpty != false,
            emptyMessage: text(budgets == nil ? "reports.budgets.unknown" : "reports.budgets.empty")
        ) {
            ForEach(budgets ?? []) { budget in
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    AdaptiveRow {
                        Text(verbatim: text.category(budget.category)).font(DSFont.body)
                    } value: {
                        Text(verbatim: text.percent(Decimal(budget.percent) / 100)).font(DSFont.amount)
                    }
                    .foregroundStyle(DSColor.textPrimary)
                    Text(verbatim: text.used(budget)).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
                }
                .accessibilityElement(children: .combine)
            }
            Text(verbatim: text("reports.budgets.footer")).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
        }
    }
}

extension ReportText {
    func used(_ budget: ReportBudget) -> String {
        let (spent, limit) = (budget.spent.formatted(locale: locale), budget.limit.formatted(locale: locale))
        return self(budget.isReached ? "reports.budgets.reached" : "reports.budgets.used", spent, limit)
    }
}
