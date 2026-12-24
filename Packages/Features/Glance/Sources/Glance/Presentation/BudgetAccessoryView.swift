import DesignSystem
import SwiftUI
import WidgetKit

/// The Lock Screen: how much of the fullest budget is left, as a percentage and never as an amount, because
/// anyone can look at it.
public struct BudgetAccessoryView: View {
    private let entry: GlanceEntry
    @Environment(\.widgetFamily) private var family

    public init(entry: GlanceEntry) { self.entry = entry }

    public var body: some View {
        let text = GlanceText(entry.language)
        Group {
            if family == .accessoryInline { inline(text) } else { circular(text) }
        }
        .privacySensitive()
        .containerBackground(.clear, for: .widget)
        .environment(\.locale, text.locale)
        .environment(\.layoutDirection, text.layoutDirection)
        .widgetURL(GlanceLink.budgets(category: budget?.category))
    }

    private var budget: GlanceBudget? {
        guard case let .shown(numbers, _) = entry.state else { return nil }
        return numbers.budgets?.first
    }

    private func sentence(_ budget: GlanceBudget, _ text: GlanceText) -> String {
        text("glance.inline", budget.name, text.percent(budget.percentLeft))
    }

    private func inline(_ text: GlanceText) -> some View {
        Label {
            Text(verbatim: budget.map { sentence($0, text) } ?? text("glance.open"))
        } icon: {
            Image(systemName: "chart.pie")
        }
    }

    @ViewBuilder private func circular(_ text: GlanceText) -> some View {
        if let budget {
            Gauge(value: Double(budget.percentLeft), in: 0...100) {
                Image(systemName: "chart.pie")
            } currentValueLabel: {
                Text(verbatim: text.percent(budget.percentLeft)).minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: sentence(budget, text)))
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: entry.state == .hidden ? "eye.slash" : "chart.pie")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: text("glance.open")))
        }
    }
}
