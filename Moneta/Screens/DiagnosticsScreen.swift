#if DEBUG
import Observability
import SwiftUI

/// What this phone has counted, for a developer. It is not in release builds, so it is not translated.
struct DiagnosticsScreen: View {
    let flags: FeatureFlags
    let counts: SessionCounts
    let health: HealthReportStore
    @State private var events: [(name: String, count: Int)] = []
    @State private var reports: [HealthReport] = []

    var body: some View {
        List {
            Section {
                ForEach(FeatureFlag.allCases, id: \.self) { row($0.rawValue, flags.isOn($0) ? "on" : "off") }
            } header: { Text(verbatim: "Flags") }
            Section {
                ForEach(events, id: \.name) { row($0.name, String($0.count)) }
            } header: { Text(verbatim: "Events, all days") }
            Section {
                if reports.isEmpty { Text(verbatim: "None yet. MetricKit delivers about once a day, on a phone.") }
                ForEach(reports.indices, id: \.self) { index in
                    let report = reports[index]
                    row(
                        report.end.formatted(date: .abbreviated, time: .omitted),
                        "\(report.launches) launches, \(report.crashes) crashes, \(report.hangs) hangs"
                    )
                }
            } header: { Text(verbatim: "MetricKit") }
        }
        .task {
            let days = await counts.all().values
            let totals = days.reduce(into: [String: Int]()) { $0.merge($1, uniquingKeysWith: +) }
            events = totals.sorted { $0.key < $1.key }.map { ($0.key, $0.value) }
            reports = await health.all()
        }
    }

    private func row(_ name: String, _ value: String) -> some View {
        LabeledContent { Text(verbatim: value) } label: { Text(verbatim: name) }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("diagnostics.\(name)")
    }
}
#endif
