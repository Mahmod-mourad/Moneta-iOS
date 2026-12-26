import Core
import DesignSystem
import SwiftUI

/// What came in, what went out, and how that compares with the period before.
struct SummaryCard: View {
    let report: Report
    let text: ReportText

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.sm) {
                line("reports.income", report.income, "income")
                line("reports.spending", report.spending, "spending")
                if !report.refunds.isZero { line("reports.refunds", report.refunds, "refunds") }
                Divider()
                line("reports.net", report.net, "net")
                Text(verbatim: comparison)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                    .accessibilityIdentifier("reports.comparison")
            }
        }
    }

    private func line(_ key: String, _ amount: Money, _ identifier: String) -> some View {
        AdaptiveRow {
            Text(verbatim: text(key)).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
        } value: {
            AmountLabel(amount)
        }
        .accessibilityIdentifier("reports.\(identifier)")
    }

    /// While a period is going on, it is compared with the same days of the one before, and says so.
    private var comparison: String {
        guard let previous = report.previousSpending, let change = report.change else {
            return text("reports.change.none")
        }
        let amount = previous.formatted(locale: text.locale)
        let end = report.isPreviousCut ? ".sameDays" : ""
        // "0% more" says nothing.
        if abs(change) < Decimal(5) / 1000 { return text("reports.change.same\(end)", amount) }
        return text("reports.change.\(change > 0 ? "more" : "less")\(end)", text.percent(abs(change)), amount)
    }
}

/// A card with a heading, and a sentence instead of the content when there is nothing to show.
struct ReportCard<Content: View>: View {
    let title: String
    var isEmpty = false
    var emptyMessage = ""
    @ViewBuilder let content: Content

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                Text(verbatim: title)
                    .font(DSFont.headline)
                    .foregroundStyle(DSColor.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                if isEmpty {
                    Text(verbatim: emptyMessage).font(DSFont.body).foregroundStyle(DSColor.textSecondary)
                } else {
                    content
                }
            }
        }
    }
}

/// What the finger is on, above the chart, where the finger does not hide it.
struct ChartCallout: View {
    let title: String
    let values: [String]

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            Text(verbatim: title).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
            ForEach(values, id: \.self) {
                Text(verbatim: $0).font(DSFont.body.monospacedDigit()).foregroundStyle(DSColor.textPrimary)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: title))
        // As the value and with the title, because a swipe up or down only says the value.
        .accessibilityValue(Text(verbatim: ([title] + values).joined(separator: ", ")))
    }
}
