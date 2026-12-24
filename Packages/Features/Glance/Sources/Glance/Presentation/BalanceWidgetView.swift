import Core
import DesignSystem
import SwiftUI
import WidgetKit

/// The total of all accounts, and next to it what was spent this month when there is room.
public struct BalanceWidgetView: View {
    private let entry: GlanceEntry
    @Environment(\.widgetFamily) private var family

    public init(entry: GlanceEntry) { self.entry = entry }

    public var body: some View {
        GlanceFrame(entry: entry, link: GlanceLink.home.url) { numbers, text in
            Label { Text(verbatim: "Moneta") } icon: { Image(systemName: "wallet.bifold") }
                .font(DSFont.caption)
                .foregroundStyle(DSColor.accent)
                .widgetAccentable()
                .accessibilityHidden(true)
            Spacer(minLength: 0)
            HStack(alignment: .bottom, spacing: DSSpacing.md) {
                figure("glance.total", numbers.total, numbers.converted.contains(.total), text)
                if family == .systemMedium {
                    figure("glance.month", numbers.monthSpending, numbers.converted.contains(.monthSpending), text)
                }
            }
        }
    }

    private func figure(_ key: String, _ amount: Money?, _ isConverted: Bool, _ text: GlanceText) -> some View {
        let value = amount?.formatted(locale: text.locale) ?? text("glance.notKnown")
        let isAbout = isConverted && amount != nil
        return GlanceFigure(
            title: text(key), value: (isAbout ? "≈ " : "") + value,
            spoken: isAbout ? "\(value). \(text("glance.answer.converted"))" : nil
        )
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
