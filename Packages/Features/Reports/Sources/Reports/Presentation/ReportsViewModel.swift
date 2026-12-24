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
    /// The one the person chose. It stays when another period has it too.
    private var chosenCurrency: Currency?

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

    /// Shows the period. The last one stays on screen until the new one is there, which is soon.
    func show() async {
        let wanted = period
        do {
            let result = try await load.execute(wanted, now: now(), calendar: calendar())
            if wanted == period { state = .loaded(result) }
        } catch is CancellationError {
            return
        } catch {
            guard wanted == period else { return }
            let code = (error as? AppError ?? .unknown).code
            AppLogger.make(category: "reports").error("A report could not be made: \(code, privacy: .public)")
            state = .failed
        }
    }

    /// Reads the transactions again.
    func refresh() async {
        await load.invalidate()
        await show()
    }

    func retry() async {
        state = .loading
        await refresh()
    }
}
