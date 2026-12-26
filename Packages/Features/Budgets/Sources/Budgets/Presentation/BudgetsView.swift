import Core
import DesignSystem
import SwiftUI

/// Every budget of this month.
struct BudgetsView: View {
    let viewModel: BudgetsViewModel
    let alerts: AlertsViewModel
    let makeEditor: (Budget?) -> BudgetEditorViewModel
    let onSelect: (String) -> Void
    let onAlertSettings: () -> Void
    let onChange: () async -> Void
    let onPull: () async -> Void
    @State private var editor: BudgetEditorViewModel?
    @Environment(\.locale) private var locale
    @Environment(\.budgetWords) private var words

    var body: some View {
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .budgetTitle("budgets.title")
            .toolbar {
                Button(action: onAlertSettings) {
                    Label { Text("budgets.alerts.title", bundle: .module) } icon: { Image(systemName: "bell") }
                }
                .accessibilityIdentifier("budgets.alerts")
                if viewModel.overview?.items.isEmpty == false, !viewModel.freeCategories.isEmpty {
                    Button(action: create) {
                        Label { Text("budgets.create", bundle: .module) } icon: { Image(systemName: "plus") }
                    }
                    .accessibilityIdentifier("budgets.create")
                }
            }
            .budgetEditor($editor, onChange: onChange)
            .followsBudgets(viewModel, alerts)
    }

    @ViewBuilder private var content: some View {
        if let overview = viewModel.overview {
            if overview.items.isEmpty, overview.missesABudget {
                // "No budgets yet" would be wrong.
                VStack(spacing: DSSpacing.md) {
                    BudgetNotices(overview: overview, failure: viewModel.failure)
                    Button(action: create) { Text("budgets.create", bundle: .module) }.buttonStyle(.ds(.secondary))
                }
                .padding(DSSpacing.md)
            } else if overview.items.isEmpty {
                EmptyStateView(
                    systemImage: "chart.pie", title: Text("budgets.empty.title", bundle: .module),
                    message: Text("budgets.empty.message", bundle: .module),
                    action: DSAction(title: Text("budgets.create", bundle: .module), handler: create)
                )
            } else {
                list(overview)
            }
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

    private func list(_ overview: BudgetOverview) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                BudgetNotices(overview: overview, failure: viewModel.failure)
                AlertPermissionCard(viewModel: alerts)
                ForEach(sorted(overview.items)) { item in
                    Button { onSelect(item.budget.category) } label: {
                        BudgetProgressCard(progress: item, state: overview.states[item.id] ?? .synced, opens: true)
                    }
                    .buttonStyle(.plain)
                    .accessibilityIdentifier("budget.\(item.budget.category)")
                }
                Text("budgets.footer", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
            .padding(DSSpacing.md)
        }
        .refreshable { await onPull() }
    }

    /// By the name that is on screen, not by the server's.
    private func sorted(_ items: [BudgetProgress]) -> [BudgetProgress] {
        items.sorted {
            words.categoryName($0.budget.category, locale)
                .compare(words.categoryName($1.budget.category, locale), locale: locale) == .orderedAscending
        }
    }

    private func create() { editor = makeEditor(nil) }
}

extension View {
    /// Loads while the screen is open: at the start, after a sync and when the app comes back.
    func followsBudgets(_ viewModel: BudgetsViewModel, _ alerts: AlertsViewModel) -> some View {
        modifier(FollowsBudgets(viewModel: viewModel, alerts: alerts))
    }
}

private struct FollowsBudgets: ViewModifier {
    let viewModel: BudgetsViewModel
    let alerts: AlertsViewModel
    @Environment(\.scenePhase) private var scenePhase

    func body(content: Content) -> some View {
        content
            .task { await viewModel.watchSync() }
            .task(id: scenePhase == .active) {
                guard scenePhase == .active else { return }
                await alerts.load()
                await viewModel.load()
            }
    }
}
