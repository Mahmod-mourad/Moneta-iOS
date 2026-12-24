import Core
import Foundation
import Observation

@MainActor
@Observable
final class ReportExportViewModel {
    private(set) var files: ReportFiles?
    private(set) var isBusy = false
    /// How often it failed, so that the same failure is announced again.
    private(set) var failures = 0
    private(set) var hasFailed = false
    private var running: Task<ReportFiles, any Error>?
    private let export: ExportReportUseCase
    private let calendar: () -> Calendar

    init(export: ExportReportUseCase, calendar: @escaping () -> Calendar = { .reports(locale: .current) }) {
        self.export = export
        self.calendar = calendar
    }

    /// The preview. Closing it removes the files.
    var isShown: Bool {
        get { files != nil }
        set { if !newValue { discard() } }
    }

    func make(_ set: ReportSet, _ report: Report, text: ReportText) async {
        guard !isBusy else { return }
        (isBusy, hasFailed) = (true, false)
        let task = Task { [export, calendar = calendar()] in
            try await export.execute(set, report, text: text, calendar: calendar)
        }
        running = task
        defer { isBusy = false }
        do {
            let made = try await task.value
            // Left in the last moment, after the files were written.
            if task.isCancelled { export.discard() } else { files = made }
        } catch is CancellationError {
            return
        } catch {
            // Leaving removes the folder, and a file that was being written then fails with an error of its own.
            if task.isCancelled { return export.discard() }
            AppLogger.make(category: "reports").error("The report could not be exported")
            hasFailed = true
            failures += 1
        }
    }

    /// Also when the person leaves the screen or logs out.
    func discard() {
        running?.cancel()
        running = nil
        files = nil
        hasFailed = false
        export.discard()
    }
}
