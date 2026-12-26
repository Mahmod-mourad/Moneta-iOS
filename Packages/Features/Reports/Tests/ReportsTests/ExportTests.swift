import Core
import Foundation
import PDFKit
@testable import Reports
import Testing

@MainActor
struct ExportTests {
    private let calendar = Fixtures.cairo
    private let now = Fixtures.date("2026-12-24 12:00")
    private let files = TemporaryFiles(name: "ExportTests-\(UUID().uuidString)")
    private let rows = [
        Fixtures.entry("2026-12-02", "-1250.50", "Rent", shop: "Landlord"),
        Fixtures.entry("2026-12-03", "-49.50", shop: "مطعم النيل"),
        Fixtures.entry("2026-12-04", "3000", "Income", shop: "Employer"),
        Fixtures.entry("2026-12-05", "9.50", shop: "Cafe"),
        Fixtures.entry("2026-12-06", "-700", "Transfer", shop: "My savings"),
        Fixtures.entry("2026-12-07", "-8", currency: .egp)
    ]

    private func text(_ language: String) -> ReportText {
        ReportText(locale: Locale(identifier: language), timeZone: calendar.timeZone) { name, _ in "[\(name)]" }
    }

    private func load(_ entries: [ReportEntry]) -> LoadReportUseCase {
        LoadReportUseCase(rows: { _ in
            ReportRows(entries: entries, isComplete: true, isStale: false)
        }, budgets: { _ in
            ReportBudgets(items: [
                ReportBudget(category: "Dining", limit: Fixtures.eur("50"), spent: Fixtures.eur("40"), percent: 80)
            ], isStale: false)
        })
    }

    private func month(_ load: LoadReportUseCase) async throws -> (ReportSet, Report) {
        let period = ReportPeriod(.month, containing: now, calendar: calendar)
        let set = try await load.execute(period, now: now, calendar: calendar)
        return (set, try #require(set.reports.first { $0.currency == .eur }))
    }

    private func pdf(_ entries: [ReportEntry], _ language: String = "en") async throws -> PDFDocument {
        let (set, report) = try await month(load(entries))
        return try #require(PDFDocument(data: ReportPDF.data(set, report, text: text(language))))
    }

    /// Spaces differ between languages, and a PDF gives its text line by line.
    private func plain(_ text: String?) -> String { (text ?? "").filter { !$0.isWhitespace } }

    @Test func thePDFHasTheNumbersAsText() async throws {
        let words = plain(try await pdf(rows).string)
        for part in [
            "December2026", "€3,000.00", "€1,300.00", "€9.50", "€1,709.50", "[Rent]", "96%", "Landlord",
            "€40.00of€50.00spent", "80%", "Notabankdocument"
        ] {
            #expect(words.contains(part), "\(part) is missing in \(words)")
        }
        #expect(!words.contains("Mysavings"), "A transfer is not a payment")
        #expect(!words.contains("reports."), "A text has no translation")
    }

    @Test(arguments: ["ar", "de"]) func thePDFIsInTheLanguageOfTheApp(language: String) async throws {
        let document = try await pdf(rows, language)
        let words = plain(document.string)
        #expect(!words.contains("reports."))
        #expect(!words.contains("Spending"))
        // What a person would type to find it.
        let known = language == "de" ? ["Ausgaben", "1.300,00"] : ["المصروفات", "مطعم النيل"]
        for word in known { #expect(!document.findString(word, withOptions: []).isEmpty, "\(word)") }
        if language == "de" { #expect(words.contains("1.300,00€")) }
        #expect(document.documentAttributes?[PDFDocumentAttribute.titleAttribute] is String)
    }

    @Test func aMonthWithoutSpendingStillHasAReport() async throws {
        let words = plain(try await pdf([Fixtures.entry("2026-12-04", "3000", "Income")]).string)
        #expect(words.contains("Nothingwasspentinthisperiod."))
    }

    @Test func manyCategoriesGoOnToTheNextPage() async throws {
        let many = (0..<60).map { Fixtures.entry("2026-12-02", "-\($0 + 1)", "Category \($0)", shop: "Shop \($0)") }
        let document = try await pdf(many)
        #expect(document.pageCount == 3)
        let words = plain(document.string)
        #expect((0..<60).allSatisfy { words.contains("[Category\($0)]") })
    }

    @Test func theFilesAreThereOnlyWhileTheyAreShown() async throws {
        let load = load(rows)
        let (set, report) = try await month(load)
        let model = ReportExportViewModel(export: ExportReportUseCase(draw: ReportPDF.data, files: files)) {
            Fixtures.cairo
        }
        await model.make(set, report, text: text("en"))
        let made = try #require(model.files)
        #expect(made.pdf.lastPathComponent == "Moneta-month-2026-12-01-EUR.pdf")
        let table = try Data(contentsOf: made.csv)
        #expect(table.starts(with: [0xEF, 0xBB, 0xBF]))
        #expect(String(bytes: table, encoding: .utf8)?.contains("مطعم النيل") == true)
        model.isShown = false
        #expect(!FileManager.default.fileExists(atPath: files.folder.path))
        #expect(!model.isShown)
    }

    @Test func savedRowsAreNamedInBothFiles() async throws {
        let load = LoadReportUseCase(
            rows: { [rows] _ in ReportRows(entries: rows, isComplete: true, isStale: true) },
            budgets: { _ in ReportBudgets(items: [], isStale: false) }
        )
        let (set, report) = try await month(load)
        let made = try await ExportReportUseCase(draw: ReportPDF.data, files: files)
            .execute(set, report, text: text("en"), calendar: Fixtures.cairo)
        #expect(made.pdf.lastPathComponent.contains("-saved") && made.csv.lastPathComponent.contains("-saved"))
        let document = try #require(PDFDocument(url: made.pdf))
        #expect(plain(document.string).contains(plain(text("en")("reports.stale"))))
        files.removeAll()
    }

    @Test func leavingWhileItIsMadeLeavesNoFiles() async throws {
        let load = load(rows)
        let (set, report) = try await month(load)
        let model = ReportExportViewModel(export: ExportReportUseCase(draw: ReportPDF.data, files: files)) {
            Fixtures.cairo
        }
        let making = Task { await model.make(set, report, text: text("en")) }
        while !model.isBusy { await Task.yield() }
        model.discard()
        await making.value
        #expect(model.files == nil)
        #expect(!model.hasFailed)
        #expect(!FileManager.default.fileExists(atPath: files.folder.path))
    }

    /// The table is written last, so everything is there when it appears. The preview must not open afterwards.
    @Test func leavingRightAfterTheFilesWereWrittenRemovesThem() async throws {
        let (set, report) = try await month(load(rows))
        let model = ReportExportViewModel(export: ExportReportUseCase(draw: ReportPDF.data, files: files)) {
            Fixtures.cairo
        }
        let making = Task { await model.make(set, report, text: text("en")) }
        let table = files.folder.appending(path: "Moneta-month-2026-12-01.csv")
        while !FileManager.default.fileExists(atPath: table.path) { try await Task.sleep(for: .microseconds(50)) }
        model.discard()
        await making.value
        #expect(!model.isShown)
        #expect(!FileManager.default.fileExists(atPath: files.folder.path))
    }

    /// The folder disappears while the files are written into it, which is an ordinary error. It took about one of five
    /// tries, so there are many.
    @Test func leavingWhileTheFilesAreWrittenIsNotAFailure() async throws {
        let (set, report) = try await month(load(rows))
        let export = ExportReportUseCase(draw: { _, _, _ in Data(count: 200_000) }, files: files)
        for _ in 0..<100 {
            let model = ReportExportViewModel(export: export) { Fixtures.cairo }
            let making = Task { await model.make(set, report, text: text("en")) }
            while !FileManager.default.fileExists(atPath: files.folder.path) { await Task.yield() }
            model.discard()
            await making.value
            #expect(!model.hasFailed && model.failures == 0 && !model.isShown)
        }
        #expect(!FileManager.default.fileExists(atPath: files.folder.path))
    }

    @Test func aFailureIsShownAndCanBeRepeated() async throws {
        let (set, report) = try await month(load(rows))
        // A file stands where the folder should be.
        let blocked = URL.temporaryDirectory.appending(path: UUID().uuidString)
        try Data().write(to: blocked)
        let export = ExportReportUseCase(
            draw: ReportPDF.data, files: TemporaryFiles(folder: blocked.appending(path: "reports"))
        )
        let model = ReportExportViewModel(export: export)
        await model.make(set, report, text: text("en"))
        #expect(model.hasFailed && model.failures == 1 && !model.isBusy && model.files == nil)
        await model.make(set, report, text: text("en"))
        #expect(model.failures == 2)
    }
}
