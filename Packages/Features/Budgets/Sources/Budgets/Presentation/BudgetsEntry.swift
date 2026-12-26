import DesignSystem
import SwiftUI

/// The way to the budgets, with the one that is nearest to its limit.
struct BudgetsEntry: View {
    let fullest: BudgetUse?
    let onOpen: () -> Void
    @Environment(\.locale) private var locale
    @Environment(\.budgetWords) private var words

    var body: some View {
        DSLinkRow(Text("budgets.title", bundle: .module), detail: detail, systemImage: "gauge.medium", action: onOpen) {
            if let fullest {
                HStack(spacing: DSSpacing.xs) {
                    if fullest.isNear {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(DSFont.caption)
                            .accessibilityLabel(Text(
                                fullest.isReached ? "budgets.level.reached" : "budgets.level.near", bundle: .module
                            ))
                    }
                    Text(verbatim: fullest.percent.formatted(.percent.locale(locale))).font(DSFont.amount)
                }
                .foregroundStyle(
                    fullest.isReached ? DSColor.danger : fullest.isNear ? DSColor.warning : DSColor.textPrimary
                )
            }
        }
        .accessibilityIdentifier("budgets.entry")
    }

    private var detail: Text? {
        fullest.map { Text(verbatim: words.categoryName($0.category, locale)) }
    }
}
