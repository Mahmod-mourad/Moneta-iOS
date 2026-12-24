import Charts
import DesignSystem
import SwiftUI

/// How the spending added up day by day. The line stops today.
struct TrendCard: View {
    let report: Report
    let text: ReportText
    @State private var selected: Date?

    var body: some View {
        ReportCard(
            title: text("reports.trend"), isEmpty: report.spending.isZero,
            emptyMessage: text("reports.categories.empty")
        ) {
            if let day = shown {
                ChartCallout(
                    title: text("reports.trend.until", text.day(day.day)),
                    values: [day.total.formatted(locale: text.locale)]
                )
                .accessibilityIdentifier("reports.trend.callout")
            }
            chart
        }
    }

    private var shown: Report.DayTotal? {
        guard let selected else { return report.days.last }
        return report.days.last { $0.day <= selected } ?? report.days.first
    }

    private var chart: some View {
        Chart {
            ForEach(report.days) { day in
                LineMark(
                    x: .value(text("reports.day"), day.day), y: .value(text("reports.amount"), day.total.plotted)
                )
                .interpolationMethod(.stepEnd)
                .foregroundStyle(DSColor.accent)
                .accessibilityLabel(text.day(day.day))
                .accessibilityValue(day.total.formatted(locale: text.locale))
            }
            if let day = shown {
                PointMark(
                    x: .value(text("reports.day"), day.day), y: .value(text("reports.amount"), day.total.plotted)
                )
                .foregroundStyle(DSColor.accent)
                .accessibilityHidden(true)
            }
        }
        .chartXScale(domain: report.period.start...report.period.end)
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let date = value.as(Date.self) {
                        Text(verbatim: report.period.length == .year ? text.shortMonth(date) : text.shortDay(date))
                            .foregroundStyle(DSColor.textPrimary)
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
        .frame(height: 200)
        .accessibilityIdentifier("reports.trend.chart")
    }
}
