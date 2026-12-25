import Core
import DesignSystem
import SwiftUI

/// What was spent of one budget. The level is said in words, never by the colour alone.
struct BudgetProgressCard: View {
    let progress: BudgetProgress
    let state: BudgetSyncState
    /// A tap leads to more.
    var opens = false
    @Environment(\.locale) private var locale
    @Environment(\.budgetWords) private var words
    @Environment(\.hidesAmounts) private var hidesAmounts

    var body: some View {
        DSCard {
            HStack(spacing: DSSpacing.sm) {
                details
                if opens {
                    Image(systemName: "chevron.forward")
                        .font(DSFont.caption)
                        .foregroundStyle(DSColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var details: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            AdaptiveRow {
                Text(verbatim: words.categoryName(progress.budget.category, locale)).font(DSFont.headline)
            } value: {
                Text(verbatim: progress.percent.formatted(.percent.locale(locale))).font(DSFont.amount)
            }
            .foregroundStyle(DSColor.textPrimary)
            ProgressView(value: Double(min(progress.percent, 100)), total: 100)
                .tint(color)
                .accessibilityHidden(true)
            // The percentage stays: it says nothing about how much money there is.
            if !hidesAmounts { amounts }
            if progress.level != .fine {
                marker(
                    progress.level == .reached ? "budgets.level.reached" : "budgets.level.near",
                    "exclamationmark.triangle.fill", color
                )
            }
            switch state {
            case .synced: EmptyView()
            case .pending: marker("budgets.sync.pending", "clock", DSColor.textPrimary)
            case .refused: marker("budgets.sync.refused", "exclamationmark.bubble", DSColor.textPrimary)
            }
        }
        .multilineTextAlignment(.leading)
    }

    @ViewBuilder private var amounts: some View {
        Text("budgets.spent \(spent) \(limit)", bundle: .module)
            .font(DSFont.body)
            .foregroundStyle(DSColor.textPrimary)
        Text(isOver ? "budgets.over \(rest)" : "budgets.left \(rest)", bundle: .module)
            .font(DSFont.caption)
            .foregroundStyle(DSColor.textPrimary)
    }

    private var color: Color {
        switch progress.level {
        case .fine: DSColor.accent
        case .near: DSColor.warning
        case .reached: DSColor.danger
        }
    }

    private var isOver: Bool { progress.isOver }
    private var spent: String { progress.spent.formatted(locale: locale) }
    private var limit: String { progress.budget.limit.formatted(locale: locale) }
    private var rest: String {
        (isOver ? progress.remaining.negated : progress.remaining).formatted(locale: locale)
    }

    private func marker(_ key: LocalizedStringKey, _ systemImage: String, _ color: Color) -> some View {
        Label { Text(key, bundle: .module) } icon: { Image(systemName: systemImage) }
            .font(DSFont.caption)
            .foregroundStyle(color)
    }
}

/// What limits how far the numbers can be trusted.
struct BudgetNotices: View {
    let overview: BudgetOverview?
    let failure: AppError?

    var body: some View {
        if failure != nil {
            StatusBanner(systemImage: "arrow.clockwise", message: Text("budgets.notice.failed", bundle: .module))
        }
        if overview?.missesABudget == true {
            StatusBanner(
                systemImage: "exclamationmark.triangle", message: Text("budgets.notice.unreadable", bundle: .module)
            )
        }
        if overview?.isStale == true {
            StatusBanner(systemImage: "wifi.slash", message: Text("budgets.notice.stale", bundle: .module))
        }
        if overview?.isComplete == false {
            StatusBanner(
                systemImage: "exclamationmark.triangle", message: Text("budgets.notice.incomplete", bundle: .module)
            )
        }
    }
}
