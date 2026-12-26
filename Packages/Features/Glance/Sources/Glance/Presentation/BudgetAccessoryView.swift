import DesignSystem
import SwiftUI
import WidgetKit

/// The Lock Screen: how much of the fullest budget is left, as a percentage and never as an amount, because
/// anyone can look at it.
public struct BudgetAccessoryView: View {
    private let entry: GlanceEntry
    @Environment(\.widgetFamily) private var family
    @Environment(\.redactionReasons) private var redaction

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
        guard case let .shown(numbers, _) = entry.state, !redaction.contains(.privacy) else { return nil }
        return numbers.budgets?.first
    }

    /// The day of the numbers, when they are more than a day old. The clock is all that has room to show it.
    private var oldSince: Date? {
        if case .shown(_, isOld: true) = entry.state { entry.savedAt } else { nil }
    }

    private var symbol: String { oldSince == nil ? "chart.pie" : "clock" }

    private func spoken(_ budget: GlanceBudget, _ text: GlanceText) -> String {
        let old = oldSince.map { ", " + text("glance.old", text.day($0)) } ?? ""
        return sentence(budget, text) + old
    }

    /// Why there is no number.
    private func reason(_ text: GlanceText) -> String {
        switch entry.state {
        case .empty: text("glance.empty")
        case .hidden: text("glance.hidden")
        case .shown where redaction.contains(.privacy): text("glance.hidden")
        case let .shown(numbers, _): text(numbers.budgets == nil ? "glance.open" : "glance.budgets.none")
        }
    }

    private func sentence(_ budget: GlanceBudget, _ text: GlanceText) -> String {
        // Isolated, because a name in Latin letters would turn the Arabic sentence around.
        text("glance.inline", "\u{2068}\(budget.name)\u{2069}", text.percent(budget.percentLeft))
    }

    private func inline(_ text: GlanceText) -> some View {
        Label {
            Text(verbatim: budget.map { sentence($0, text) } ?? text("glance.open"))
        } icon: {
            Image(systemName: symbol)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: budget.map { spoken($0, text) } ?? reason(text)))
    }

    @ViewBuilder private func circular(_ text: GlanceText) -> some View {
        if let budget {
            Gauge(value: Double(budget.percentLeft), in: 0...100) {
                Image(systemName: symbol)
            } currentValueLabel: {
                Text(verbatim: text.percent(budget.percentLeft)).minimumScaleFactor(0.6)
            }
            .gaugeStyle(.accessoryCircular)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: spoken(budget, text)))
        } else {
            ZStack {
                AccessoryWidgetBackground()
                Image(systemName: entry.state == .hidden ? "eye.slash" : "chart.pie")
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: reason(text)))
        }
    }
}
