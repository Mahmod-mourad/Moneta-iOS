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
                    .accessibilityAddTraits(.isHeader)
                if summary.isStale { StaleBanner() }
                ForEach(summary.facts, id: \.total.currency) { facts in
                    if summary.facts.count > 1 {
                        Text(verbatim: facts.total.currency.rawValue).font(DSFont.caption).bold()
                    }
                    // Saved rows may miss the end of the month, so "less than before" could be false.
                    if !summary.isStale { InsightsStrings.text(changeKey(facts.change)).font(DSFont.body) }
                    figures(facts)
                }
            }
        }
        .accessibilityIdentifier("insights.summary")
    }

    @ViewBuilder
    private func figures(_ facts: MonthlyFacts) -> some View {
        row(Text("insights.summary.total", bundle: .module), facts.total.formatted(locale: locale))
        if let previous = facts.previous {
            row(Text("insights.summary.previous", bundle: .module), previous.formatted(locale: locale))
        }
        ForEach(facts.top, id: \.name) { category in
            row(InsightsStrings.category(category.name), category.amount.formatted(locale: locale))
        }
    }

    private func row(_ title: Text, _ value: String) -> some View {
        AdaptiveRow {
            title.font(DSFont.body).foregroundStyle(DSColor.textSecondary)
        } amount: {
            Text(verbatim: value).font(DSFont.amount)
        }
    }

    private func changeKey(_ change: MonthlyFacts.Change) -> String {
        switch change {
        case .more: "insights.summary.more"
        case .less: "insights.summary.less"
        case .same: "insights.summary.same"
        case .unknown: "insights.summary.noPrevious"
        }
    }
}
