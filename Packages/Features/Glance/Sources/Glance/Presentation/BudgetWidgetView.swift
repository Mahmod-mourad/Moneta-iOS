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
        BudgetWidgetContent(entry: entry, isMedium: family == .systemMedium, seenButton: seenButton)
    }
}

struct BudgetWidgetContent<SeenButton: View>: View {
    let entry: GlanceEntry
    let isMedium: Bool
    let seenButton: ([String], Text) -> SeenButton
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        GlanceFrame(
            entry: entry, link: GlanceLink.budgets(category: linked), largest: isMedium ? .accessibility1 : .xxLarge
        ) { numbers, text in
            if let budgets = numbers.budgets, let first = budgets.first {
                if isMedium {
                    let rows = Self.rows(at: typeSize, isOld: isOld)
                    medium(Array(budgets.prefix(rows)), warnings(numbers), numbers.month, text)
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

    /// Fewer rows with larger text. A widget cannot scroll, and the first thing to be cut off would be how old it is.
    static func rows(at size: DynamicTypeSize, isOld: Bool) -> Int {
        let rows = size <= .xLarge ? 3 : size <= .xxxLarge ? 2 : 1
        return isOld ? max(rows - 1, 1) : rows
    }

    private var isOld: Bool {
        if case .shown(_, isOld: true) = entry.state { true } else { false }
    }

    /// The small widget shows one budget and opens it. The medium one opens the list.
    private var linked: String? {
        guard !isMedium, case let .shown(numbers, _) = entry.state else { return nil }
        return numbers.budgets?.first?.category
    }

    /// Of every budget, also those that have no room here.
    private func warnings(_ numbers: GlanceNumbers) -> [GlanceBudget] {
        (numbers.budgets ?? []).filter { $0.level != .fine && !entry.seen.contains($0.warningID(in: numbers.month)) }
    }

    @ViewBuilder private func small(_ budget: GlanceBudget, _ text: GlanceText) -> some View {
        HStack(spacing: DSSpacing.xs) {
            LevelMark(level: budget.level, text: text)
            Text(verbatim: budget.name).foregroundStyle(DSColor.textPrimary).lineLimit(1).minimumScaleFactor(0.7)
        }
        .font(DSFont.headline)
        Spacer(minLength: 0)
        GlanceFigure(title: text("glance.left"), value: text.percent(budget.percentLeft))
        // The figure over it says the same number.
        if typeSize <= .xLarge || !isOld { BudgetBar(budget: budget, text: text).accessibilityHidden(true) }
        if typeSize <= .xLarge {
            Text(verbatim: spent(budget, text))
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
        }
    }

    @ViewBuilder private func medium(
        _ budgets: [GlanceBudget], _ warnings: [GlanceBudget], _ month: DateInterval, _ text: GlanceText
    ) -> some View {
        if warnings.isEmpty {
            Text(verbatim: text("glance.budgets")).font(DSFont.headline).foregroundStyle(DSColor.textPrimary)
        } else {
            let isReached = warnings.contains { $0.level == .reached }
            HStack {
                Label {
                    Text(verbatim: text(isReached ? "glance.warning.reached" : "glance.warning"))
                } icon: {
                    Image(systemName: "exclamationmark.triangle.fill")
                }
                    .font(DSFont.caption.bold())
                    .foregroundStyle(DSColor.danger)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Spacer(minLength: DSSpacing.sm)
                seenButton(
                    warnings.map { $0.warningID(in: month) },
                    Text(verbatim: text("glance.seen")).accessibilityLabel(Text(verbatim: text("glance.seen.action")))
                )
                    .buttonStyle(RoomyButton())
                    .font(DSFont.caption.bold())
                    .tint(DSColor.accent)
            }
        }
        ForEach(budgets) { budget in
            VStack(spacing: 2) {
                HStack(spacing: DSSpacing.xs) {
                    LevelMark(level: budget.level, text: text)
                    Text(verbatim: budget.name).lineLimit(1)
                    Spacer(minLength: DSSpacing.sm)
                    amount(budget, text)
                }
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textPrimary)
                BudgetBar(budget: budget, text: text)
            }
            .accessibilityElement(children: .combine)
        }
    }

    /// In full size when it fits. Asked to shrink, a text also does so beside free space, and each row would have a size
    /// of its own.
    private func amount(_ budget: GlanceBudget, _ text: GlanceText) -> some View {
        // With larger text the two amounts would leave no room for the name.
        let words = typeSize <= .xLarge
            ? spent(budget, text) : text("glance.percentLeft", text.percent(budget.percentLeft))
        let amount = Text(verbatim: words).monospacedDigit().lineLimit(1)
        return ViewThatFits(in: .horizontal) {
            amount.fixedSize()
            amount.minimumScaleFactor(0.6)
        }
        .layoutPriority(1)
    }

    private func spent(_ budget: GlanceBudget, _ text: GlanceText) -> String {
        text("glance.spent", budget.spent.formatted(locale: text.locale), budget.limit.formatted(locale: text.locale))
    }
}

/// Easier to hit than its words are tall. The row stays as low as it was, because the budgets need the room.
private struct RoomyButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(DSColor.accent)
            .padding(.horizontal, DSSpacing.md)
            .padding(.vertical, DSSpacing.sm)
            .background(DSColor.accent.opacity(configuration.isPressed ? 0.3 : 0.15), in: Capsule())
            .padding(DSSpacing.sm)
            .contentShape(Rectangle())
            .padding(-DSSpacing.sm)
    }
}

/// Says with a shape and in words what the color of the bar says, which nobody sees when the Home Screen is tinted.
private struct LevelMark: View {
    let level: GlanceBudget.Level
    let text: GlanceText

    var body: some View {
        if level != .fine {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(level.color)
                .accessibilityLabel(
                    Text(verbatim: text(level == .reached ? "glance.warning.reached" : "glance.warning"))
                )
        }
    }
}

private struct BudgetBar: View {
    let budget: GlanceBudget
    let text: GlanceText

    var body: some View {
        ProgressView(value: Double(min(budget.percent, 100)), total: 100)
            .tint(budget.level.color)
            .widgetAccentable()
            .accessibilityLabel(Text(verbatim: text("glance.left")))
            .accessibilityValue(Text(verbatim: text.percent(budget.percentLeft)))
    }
}

private extension GlanceBudget.Level {
    var color: Color {
        switch self {
        case .fine: DSColor.accent
        case .near: DSColor.warning
        case .reached: DSColor.danger
        }
    }
}
