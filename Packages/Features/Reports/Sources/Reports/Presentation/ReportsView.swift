import Core
import DesignSystem
import SwiftUI

/// The reports of one period: totals, three charts, shops, budgets and the export.
struct ReportsView: View {
    @Bindable var viewModel: ReportsViewModel
    @Bindable var export: ReportExportViewModel
    let categoryName: @Sendable (String, Locale) -> String
    @Environment(\.locale) private var locale
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        let text = ReportText(locale: locale, timeZone: .current, categoryName: categoryName)
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                PeriodPicker(viewModel: viewModel, text: text)
                content(text)
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
        .navigationTitle(text("reports.title"))
        .refreshable { await viewModel.refresh() }
        .task(id: scenePhase == .active) { if scenePhase == .active { await viewModel.refresh() } }
        .onChange(of: viewModel.period) {
            export.discard()
            Task {
                await viewModel.show()
                // The focus stays on the arrow, so VoiceOver would say nothing about what is there now.
                if let result = viewModel.spokenResult(text) { AccessibilityNotification.Announcement(result).post() }
            }
        }
        .dsSheet(isPresented: $export.isShown) { ReportPreview(viewModel: export, text: text) }
        .onChange(of: export.failures) {
            AccessibilityNotification.Announcement(text("reports.export.failed")).post()
        }
        .onDisappear { export.discard() }
    }

    @ViewBuilder private func content(_ text: ReportText) -> some View {
        switch viewModel.state {
        case .loading: LoadingView().frame(minHeight: 240)
        case .failed:
            ErrorStateView(
                title: Text(verbatim: text("reports.error.title")),
                message: Text(verbatim: text("reports.error.message")),
                onRetry: { Task { await viewModel.retry() } }
            )
        case let .loaded(set): loaded(set, text)
        }
    }

    @ViewBuilder private func loaded(_ set: ReportSet, _ text: ReportText) -> some View {
        if set.isStale {
            StatusBanner(systemImage: "wifi.slash", message: Text(verbatim: text("reports.stale")))
        }
        if !set.isComplete {
            ErrorStateView(
                title: Text(verbatim: text("reports.incomplete.title")),
                message: Text(verbatim: text("reports.incomplete.message")),
                onRetry: { Task { await viewModel.retry() } }
            )
        } else if let report = viewModel.report {
            if viewModel.currencies.count > 1 { currencies(text) }
            SummaryCard(report: report, text: text)
            // What was chosen in a chart belongs to its report.
            Group {
                CategoryCard(report: report, text: text)
                MonthsCard(report: report, text: text)
                TrendCard(report: report, text: text)
            }
            .id(ChartID(period: set.period, currency: report.currency))
            ShopsCard(report: report, text: text)
            if set.period.length == .month { ReportBudgetsCard(budgets: set.budgets, text: text) }
            ExportButton(viewModel: export, set: set, report: report, text: text)
        } else {
            EmptyStateView(
                systemImage: "chart.bar", title: Text(verbatim: text("reports.empty.title")),
                message: Text(verbatim: text("reports.empty.message"))
            )
        }
    }

    private func currencies(_ text: ReportText) -> some View {
        Picker(selection: $viewModel.currency) {
            ForEach(viewModel.currencies, id: \.self) { Text(verbatim: $0.rawValue).tag(Currency?.some($0)) }
        } label: {
            Text(verbatim: text("reports.currency"))
        }
        .pickerStyle(.segmented)
        .accessibilityIdentifier("reports.currency")
    }
}

private struct ChartID: Hashable {
    let period: ReportPeriod
    let currency: Currency
}
