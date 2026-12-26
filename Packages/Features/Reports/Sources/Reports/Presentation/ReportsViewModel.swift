import Core
import Foundation
import Observation

@MainActor
@Observable
final class ReportsViewModel {
    enum State: Equatable {
        case loading, failed
        case loaded(ReportSet)
    }

    private(set) var state: State = .loading
    private(set) var period: ReportPeriod
    /// The one the person chose, or saw first. It stays when another period has it too, so that going from month to
    /// month never compares one currency with another.
    private var chosenCurrency: Currency?

    private var requests = 0
    private let load: LoadReportUseCase
    private let now: () -> Date
    private let calendar: () -> Calendar

    init(
        load: LoadReportUseCase, now: @escaping () -> Date = { Date() },
        calendar: @escaping () -> Calendar = { .reports(locale: .current) }
    ) {
        self.load = load
        self.now = now
        self.calendar = calendar
        period = ReportPeriod(.month, containing: now(), calendar: calendar())
    }

    var length: PeriodLength {
        get { period.length }
        set {
            guard newValue != period.length else { return }
            // The end of a finished period, so that going from last year to months shows its December.
            let last = min(period.end.addingTimeInterval(-1), now())
            period = ReportPeriod(newValue, containing: last, calendar: calendar())
        }
    }

    var canGoForward: Bool { period.end <= now() }

    func step(by count: Int) {
        guard count < 0 || canGoForward else { return }
        period = period.moved(by: count, calendar: calendar())
    }

    var set: ReportSet? { if case let .loaded(set) = state { set } else { nil } }
    var currencies: [Currency] { self.set?.reports.map(\.currency) ?? [] }

    var currency: Currency? {
        get { chosenCurrency.flatMap { currencies.contains($0) ? $0 : nil } ?? currencies.first }
        set { chosenCurrency = newValue }
    }

    var report: Report? { self.set?.reports.first { $0.currency == currency } }

    /// Shows the period. Numbers of another one are never under its name.
    func show() async {
        requests += 1
        let (mine, wanted) = (requests, period)
        if self.set?.period != wanted { state = .loading }
        do {
            let result = try await load.execute(wanted, now: now(), calendar: calendar())
            // Only the newest request counts, also when an older one for the same period ends after it.
            guard mine == requests else { return }
            state = .loaded(result)
            if chosenCurrency == nil { chosenCurrency = currencies.first }
        } catch is CancellationError {
            return
        } catch {
            guard mine == requests else { return }
            let code = (error as? AppError ?? .unknown).code
            AppLogger.make(category: "reports").error("A report could not be made: \(code, privacy: .public)")
            state = .failed
        }
    }

    /// What is on screen after another period was chosen. Nil while it is loading.
    func spokenResult(_ text: ReportText) -> String? {
        let title = text.title(of: period)
        switch state {
        case .loading: return nil
        case .failed: return "\(title). \(text("reports.error.title"))"
        case let .loaded(set):
            guard set.isComplete else { return "\(title). \(text("reports.incomplete.title"))" }
            guard let report else { return "\(title). \(text("reports.empty.title"))" }
            return "\(title). \(text("reports.spending")): \(report.spending.formatted(locale: text.locale))"
        }
    }

    /// Reads the transactions again.
    func refresh() async {
        // Built again from its middle, which is in the same month in every time zone, in case the phone has travelled.
        let middle = period.start.addingTimeInterval(period.end.timeIntervalSince(period.start) / 2)
        period = ReportPeriod(period.length, containing: middle, calendar: calendar())
        await load.invalidate()
        await show()
    }

    func retry() async {
        state = .loading
        await refresh()
    }
}
