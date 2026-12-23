import DesignSystem
import SwiftUI

/// Last month in short. The figures are always shown, whatever the sentence says.
struct SummaryCard: View {
    let viewModel: SummaryViewModel
    @Environment(\.locale) private var locale

    var body: some View {
        VStack {
            if let summary = viewModel.summary, !summary.facts.isEmpty { card(summary) }
        }
        .task { await viewModel.load() }
    }

    private func card(_ summary: MonthlySummary) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                Text("insights.summary.title", bundle: .module).font(DSFont.caption).bold()
                ForEach(summary.facts, id: \.total.currency) { facts in figures(facts) }
            }
        }
        .accessibilityIdentifier("insights.summary")
    }

    @ViewBuilder
    private func figures(_ facts: MonthlyFacts) -> some View {
        Text(changeKey(facts.change), bundle: .module).font(DSFont.body)
        row(Text("insights.summary.total", bundle: .module), facts.total.formatted(locale: locale))
        if let previous = facts.previous {
            row(Text("insights.summary.previous", bundle: .module), previous.formatted(locale: locale))
        }
        ForEach(facts.top, id: \.name) { category in
            let name = Text(InsightsStrings.categoryKey(category.name), bundle: .module)
            row(name, category.amount.formatted(locale: locale))
        }
    }

    private func row(_ title: Text, _ value: String) -> some View {
        HStack {
            title.font(DSFont.body).foregroundStyle(DSColor.textSecondary)
            Spacer(minLength: DSSpacing.sm)
            Text(verbatim: value).font(DSFont.amount)
        }
        .accessibilityElement(children: .combine)
    }

    private func changeKey(_ change: MonthlyFacts.Change) -> LocalizedStringKey {
        switch change {
        case .more: "insights.summary.more"
        case .less: "insights.summary.less"
        case .same: "insights.summary.same"
        case .unknown: "insights.summary.noPrevious"
        }
    }
}
