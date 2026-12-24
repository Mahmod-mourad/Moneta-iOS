import Charts
import Core
import DesignSystem
import SwiftUI

/// Income next to spending, month by month.
struct MonthsCard: View {
    let report: Report
    let text: ReportText
    @State private var selected: Date?

    var body: some View {
        ReportCard(
            title: text("reports.months"), isEmpty: report.months.allSatisfy { $0.income.isZero && $0.spending.isZero },
            emptyMessage: text("reports.months.empty")
        ) {
            if let month = shown {
                ChartCallout(title: text.month(month.month), values: [
                    "\(text("reports.income")): \(month.income.formatted(locale: text.locale))",
                    "\(text("reports.spending")): \(month.spending.formatted(locale: text.locale))"
                ])
                .accessibilityIdentifier("reports.months.callout")
            }
            chart
        }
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
        .frame(height: 220)
        .accessibilityIdentifier("reports.months.chart")
    }

    private func bar(_ month: Report.MonthFlow, _ key: String, _ amount: Money) -> some ChartContent {
        BarMark(
            x: .value(text("reports.month"), month.month, unit: .month),
            y: .value(text("reports.amount"), amount.plotted)
        )
        .cornerRadius(3)
        .foregroundStyle(by: .value(text("reports.kind"), text(key)))
        .position(by: .value(text("reports.kind"), text(key)))
        .opacity(selected == nil || shown == month ? 1 : 0.45)
        .accessibilityLabel("\(text.month(month.month)), \(text(key))")
        .accessibilityValue(amount.formatted(locale: text.locale))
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
