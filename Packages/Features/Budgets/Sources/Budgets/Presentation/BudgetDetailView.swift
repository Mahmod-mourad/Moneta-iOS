import Core
import DesignSystem
import SwiftUI

/// One budget. Also what a notification opens, so the budget may be gone by then.
struct BudgetDetailView: View {
    let category: String
    let viewModel: BudgetsViewModel
    let alerts: AlertsViewModel
    let makeEditor: (Budget?) -> BudgetEditorViewModel
    let onTransactions: (Date) -> Void
    let onChange: () async -> Void
    let onPull: () async -> Void
    @State private var editor: BudgetEditorViewModel?
    @Environment(\.locale) private var locale
    @Environment(\.budgetWords) private var words

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .navigationTitle(Text(verbatim: words.categoryName(category, locale)))
            .budgetEditor($editor, onChange: onChange)
            .announces("budgets.saveFailed", after: viewModel.failedDrops)
            .followsBudgets(viewModel, alerts)
    }

    @ViewBuilder private var content: some View {
        if let overview = viewModel.overview, let progress = overview[category] {
            details(progress, state: overview.states[category] ?? .synced, month: overview.month.start)
        } else if viewModel.overview != nil {
            EmptyStateView(
                systemImage: "chart.pie", title: Text("budgets.gone.title", bundle: .module),
                message: Text("budgets.gone.message", bundle: .module)
            )
        } else if viewModel.failure != nil {
            ErrorStateView(
                title: Text("budgets.error.title", bundle: .module),
                message: Text("budgets.error.message", bundle: .module),
                onRetry: { Task { await viewModel.load() } }
            )
        } else {
            LoadingView()
        }
    }

    private func details(_ progress: BudgetProgress, state: BudgetSyncState, month: Date) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                BudgetNotices(overview: viewModel.overview, failure: viewModel.failure)
                BudgetProgressCard(progress: progress, state: state)
                Text("budgets.warnAt \(progress.budget.warnAt.formatted(.percent.locale(locale)))", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                if state == .refused { refused }
                AlertPermissionCard(viewModel: alerts)
                Button { onTransactions(month) } label: { Text("budgets.transactions", bundle: .module) }
                    .buttonStyle(.ds(.primary))
                    .accessibilityIdentifier("budget.transactions")
                Button { editor = makeEditor(progress.budget) } label: { Text("budgets.edit", bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .accessibilityIdentifier("budget.edit")
            }
            .padding(DSSpacing.md)
        }
        .refreshable { await onPull() }
    }

    private var refused: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            Text("budgets.refused.message", bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
            if viewModel.dropFailed { BudgetSaveFailed() }
            Button { Task { await viewModel.dropChange(of: category) } } label: {
                Text("budgets.refused.drop", bundle: .module)
            }
            .buttonStyle(.ds(.secondary))
        }
    }
}

struct BudgetSaveFailed: View {
    var body: some View {
        Label { Text("budgets.saveFailed", bundle: .module) } icon: { Image(systemName: "exclamationmark.circle.fill") }
            .font(DSFont.caption)
            .foregroundStyle(DSColor.danger)
    }
}
