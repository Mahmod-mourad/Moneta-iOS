import Charts
import DesignSystem
import SwiftUI

/// Where the money went. Bars and not a ring: lengths are easier to compare, and no category needs a colour of its own.
struct CategoryCard: View {
    let report: Report
    let text: ReportText
    @State private var selected: String?
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ReportCard(
            title: text("reports.categories"), isEmpty: report.categories.isEmpty,
            emptyMessage: text("reports.categories.empty")
        ) {
            if typeSize.isAccessibilitySize {
                // The names would take the whole width of a chart.
                ForEach(report.categories) { slice in
                    AdaptiveRow {
                        Text(verbatim: text.category(slice.name)).font(DSFont.body)
                    } value: {
                        Text(verbatim: details(slice)).font(DSFont.body)
                    }
                    .foregroundStyle(DSColor.textPrimary)
                }
            } else {
                if let slice = shown {
                    ChartCallout(title: text.category(slice.name), values: [details(slice)])
                        .chartSteps { move(by: $0) }
                        .accessibilityIdentifier("reports.category.callout")
                }
                CategoryChart(slices: report.categories, text: text, selected: shown?.name)
                    .chartYSelection(value: $selected)
                    // A tap, as in `MonthsCard`.
                    .chartGesture { chart in
                        SpatialTapGesture().onEnded { chart.selectYValue(at: $0.location.y) }
                    }
                    .accessibilityIdentifier("reports.category.chart")
            }
        }
    }

    /// The largest one until something is chosen.
    private var shown: Report.Slice? {
        report.categories.first { text.category($0.name) == selected } ?? report.categories.first
    }

    private func move(by step: Int) {
        guard let next = report.categories.step(step, from: shown) else { return }
        selected = text.category(next.name)
    }

    private func details(_ slice: Report.Slice) -> String {
        "\(slice.amount.formatted(locale: text.locale)) · \(text.percent(slice.share))"
    }
}

/// Also drawn into the PDF.
struct CategoryChart: View {
    let slices: [Report.Slice]
    let text: ReportText
    var selected: String?
    var color = DSColor.accent
    var labels = DSColor.textPrimary
    /// On screen a row is tapped, so it is as high as a button.
    var isPrinted = false
    @ScaledMetric(relativeTo: .caption) private var textHeight: CGFloat = 32

    private var rowHeight: CGFloat { isPrinted ? textHeight : max(DSTarget.minimum, textHeight) }

    /// The names stand in rows of their own. The labels of the chart's axis are not in the middle of their bars.
    var body: some View {
        HStack(alignment: .top, spacing: DSSpacing.sm) {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(slices) { slice in
                    Text(verbatim: text.category(slice.name))
                        .font(DSFont.caption)
                        .foregroundStyle(labels)
                        .frame(height: rowHeight)
                }
            }
            // Each bar says its name.
            .accessibilityHidden(true)
            chart
        }
    }

    private var chart: some View {
        Chart(slices) { slice in
            BarMark(
                x: .value(text("reports.amount"), slice.amount.plotted),
                y: .value(text("reports.category"), text.category(slice.name))
            )
            .cornerRadius(4)
            .foregroundStyle(color.opacity(selected == nil || selected == slice.name ? 1 : ChartStyle.notChosen))
            .accessibilityLabel(text.category(slice.name))
            .accessibilityValue("\(slice.amount.formatted(locale: text.locale)), \(text.percent(slice.share))")
        }
        .chartXAxis {
            AxisMarks(values: .automatic(desiredCount: 4)) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let amount = value.as(Double.self) {
                        Text(verbatim: text.axis(amount)).foregroundStyle(labels)
                    }
                }
            }
        }
        .chartYAxis(.hidden)
        .chartPlotStyle { $0.frame(height: CGFloat(slices.count) * rowHeight) }
    }
}
