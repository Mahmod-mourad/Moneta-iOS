import DesignSystem
import SwiftUI
import WidgetKit

/// The fullest budget, or the three fullest with a warning when there is room.
///
/// `seenButton` makes the button that marks warnings as seen. The widget target makes it, because the system only finds
/// intents that are compiled there.
public struct BudgetWidgetView<SeenButton: View>: View {
    private let entry: GlanceEntry
    private let seenButton: ([String], Text) -> SeenButton
    @Environment(\.widgetFamily) private var family

    public init(entry: GlanceEntry, @ViewBuilder seenButton: @escaping ([String], Text) -> SeenButton) {
        self.entry = entry
        self.seenButton = seenButton
    }

    public var body: some View {
        GlanceFrame(entry: entry, link: GlanceLink.budgets(category: linked)) { numbers, text in
            if let budgets = numbers.budgets, let first = budgets.first {
                if family == .systemMedium {
                    medium(Array(budgets.prefix(3)), warnings(numbers), text)
                } else {
                    small(first, text)
                }
            } else {
                Text(verbatim: text("glance.budgets")).font(DSFont.headline).foregroundStyle(DSColor.textPrimary)
                Text(verbatim: text(numbers.budgets == nil ? "glance.budgets.unknown" : "glance.budgets.none"))
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
        }
    }

    /// The small widget shows one budget and opens it. The medium one opens the list.
    private var linked: String? {
        guard family != .systemMedium, case let .shown(numbers, _) = entry.state else { return nil }
        return numbers.budgets?.first?.category
    }

    /// Of every budget, also those that have no room here.
    private func warnings(_ numbers: GlanceNumbers) -> [String] {
        (numbers.budgets ?? []).filter { $0.level != .fine }.map { $0.warningID(in: numbers.month) }
            .filter { !entry.seen.contains($0) }
    }

    @ViewBuilder private func small(_ budget: GlanceBudget, _ text: GlanceText) -> some View {
        Text(verbatim: budget.name).font(DSFont.headline).foregroundStyle(DSColor.textPrimary).lineLimit(1)
        Spacer(minLength: 0)
        GlanceFigure(title: text("glance.left"), value: text.percent(budget.percentLeft))
        BudgetBar(budget: budget, text: text)
        Text(verbatim: spent(budget, text))
            .font(DSFont.caption)
            .foregroundStyle(DSColor.textSecondary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }

    @ViewBuilder private func medium(
        _ budgets: [GlanceBudget], _ warnings: [String], _ text: GlanceText
    ) -> some View {
        if warnings.isEmpty {
            Text(verbatim: text("glance.budgets")).font(DSFont.headline).foregroundStyle(DSColor.textPrimary)
        } else {
            HStack {
                Label {
                    Text(verbatim: text("glance.warning"))
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                    .font(DSFont.caption.bold())
                    .foregroundStyle(DSColor.danger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: DSSpacing.sm)
                seenButton(warnings, Text(verbatim: text("glance.seen")))
                    .font(DSFont.caption.bold())
                    .tint(DSColor.accent)
            }
        }
        ForEach(budgets) { budget in
            VStack(spacing: 2) {
                HStack {
                    Text(verbatim: budget.name).lineLimit(1)
                    Spacer(minLength: DSSpacing.sm)
                    Text(verbatim: spent(budget, text)).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                }
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textPrimary)
                BudgetBar(budget: budget, text: text)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func spent(_ budget: GlanceBudget, _ text: GlanceText) -> String {
        text("glance.spent", budget.spent.formatted(locale: text.locale), budget.limit.formatted(locale: text.locale))
    }
}

private struct BudgetBar: View {
    let budget: GlanceBudget
    let text: GlanceText

    var body: some View {
        ProgressView(value: Double(min(budget.percent, 100)), total: 100)
            .tint(budget.level == .fine ? DSColor.accent : DSColor.danger)
            .accessibilityLabel(Text(verbatim: text("glance.left")))
            .accessibilityValue(Text(verbatim: text.percent(budget.percentLeft)))
    }
}
