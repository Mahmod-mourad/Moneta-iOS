import Charts
import Core
import DesignSystem
import SwiftUI

/// Income next to spending, month by month.
struct MonthsCard: View {
    let report: Report
    let text: ReportText
    @State private var selected: Date?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 220

    var body: some View {
        ReportCard(
            title: text("reports.months"), isEmpty: report.months.allSatisfy { $0.income.isZero && $0.spending.isZero },
            emptyMessage: text("reports.months.empty")
        ) {
            if typeSize.isAccessibilitySize {
                // The words of the axes would leave no room for bars.
                ForEach(report.months) { ChartCallout(title: text.month($0.month), values: values($0)) }
            } else if let month = shown {
                ChartCallout(title: text.month(month.month), values: values(month))
                    .chartSteps { step in
                        if let next = report.months.step(step, from: month) { selected = next.month }
                    }
                    .accessibilityIdentifier("reports.months.callout")
                legend
                chart
            }
        }
    }

    private func values(_ month: Report.MonthFlow) -> [String] {
        [
            "\(text("reports.income")): \(month.income.formatted(locale: text.locale))",
            "\(text("reports.spending")): \(month.spending.formatted(locale: text.locale))"
        ]
    }

    /// The arrows are on the bars, too, because the two colours look the same in grey.
    private var legend: some View {
        HStack(spacing: DSSpacing.md) {
            Label { Text(verbatim: text("reports.income")) } icon: { FlowIcon(isIncome: true) }
            Label { Text(verbatim: text("reports.spending")) } icon: { FlowIcon(isIncome: false) }
        }
        .font(DSFont.caption)
        .foregroundStyle(DSColor.textPrimary)
        // Each bar says what it is.
        .accessibilityHidden(true)
    }

    private var shown: Report.MonthFlow? {
        guard let selected else { return report.months.last }
        return report.months.last { $0.month <= selected } ?? report.months.first
    }

    private var chart: some View {
        Chart(report.months) { month in
            bar(month, "reports.income", month.income)
            bar(month, "reports.spending", month.spending)
        }
        .chartForegroundStyleScale([
            text("reports.income"): DSColor.success, text("reports.spending"): DSColor.accent
        ])
        .chartLegend(.hidden)
        .chartXAxis {
            AxisMarks(values: report.months.map(\.month)) { value in
                AxisValueLabel(centered: true) {
                    if let date = value.as(Date.self) {
                        Text(verbatim: text.shortMonth(date)).foregroundStyle(DSColor.textPrimary)
                    }
                }
            }
        }
        .chartYAxis { amountAxis(text) }
        .chartXSelection(value: $selected)
        // A tap, and it stays. The drag that charts use by themselves would stop the page from scrolling.
        .chartGesture { chart in
            SpatialTapGesture().onEnded { chart.selectXValue(at: $0.location.x) }
        }
        .frame(height: height)
        .accessibilityIdentifier("reports.months.chart")
    }

    private func bar(_ month: Report.MonthFlow, _ key: String, _ amount: Money) -> some ChartContent {
        BarMark(
            x: .value(text("reports.month"), month.month, unit: .month),
            y: .value(text("reports.amount"), amount.plotted)
        )
        .cornerRadius(3)
        .annotation(position: .top, spacing: 2) {
            if !amount.isZero { FlowIcon(isIncome: key == "reports.income").font(DSFont.caption) }
        }
        .foregroundStyle(by: .value(text("reports.kind"), text(key)))
        .position(by: .value(text("reports.kind"), text(key)))
        .opacity(selected == nil || shown == month ? 1 : ChartStyle.notChosen)
        .accessibilityLabel("\(text.month(month.month)), \(text(key))")
        .accessibilityValue(amount.formatted(locale: text.locale))
    }
}

private struct FlowIcon: View {
    let isIncome: Bool

    var body: some View {
        Image(systemName: isIncome ? "arrow.down" : "arrow.up")
            .foregroundStyle(isIncome ? DSColor.success : DSColor.accent)
            .accessibilityHidden(true)
    }
}

@AxisContentBuilder
func amountAxis(_ text: ReportText) -> some AxisContent {
    AxisMarks(values: .automatic(desiredCount: 4)) { value in
        AxisGridLine()
        AxisValueLabel {
            if let amount = value.as(Double.self) {
                Text(verbatim: text.axis(amount)).foregroundStyle(DSColor.textPrimary)
            }
        }
    }
}
