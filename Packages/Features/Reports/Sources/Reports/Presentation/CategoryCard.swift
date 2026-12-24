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
    @ScaledMetric(relativeTo: .caption) private var rowHeight: CGFloat = 32

    var body: some View {
        Chart(slices) { slice in
            BarMark(
                x: .value(text("reports.amount"), slice.amount.plotted),
                y: .value(text("reports.category"), text.category(slice.name))
            )
            .cornerRadius(4)
            .foregroundStyle(color.opacity(selected == nil || selected == slice.name ? 1 : 0.45))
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
        .chartYAxis {
            // Beside the bars. By itself the PDF puts the names on top of them.
            AxisMarks(preset: .extended, position: .leading) { value in
                AxisValueLabel(centered: true) {
                    if let name = value.as(String.self) {
                        Text(verbatim: name).font(DSFont.caption).foregroundStyle(labels)
                    }
                }
            }
        }
        .frame(height: CGFloat(slices.count) * rowHeight + 28)
    }
}
