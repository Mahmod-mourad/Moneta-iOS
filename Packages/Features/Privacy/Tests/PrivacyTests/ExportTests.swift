import Core
import Foundation
import PDFKit
import Testing
@testable import Privacy

struct ExportJSONTests {
    private func object(_ data: PersonalData) throws -> [String: Any] {
        let json = try ExportJSON.data(data, exportedAt: moment("2026-12-24T08:00:00Z"))
        return try #require(try JSONSerialization.jsonObject(with: json) as? [String: Any])
    }

    @Test func hasEverythingAndAFormatVersion() throws {
        let export = try object(sample([transaction("t1", "-12.50")]))
        #expect(export["format"] as? String == "moneta-export")
        #expect(export["version"] as? Int == 1)
        #expect(export["exportedAt"] as? String == "2026-12-24T08:00:00Z")
        let profile = try #require(export["profile"] as? [String: String])
        #expect(profile == ["name": "Layla Hassan", "email": "demo@moneta.test", "memberSince": "2023-03-14"])
        #expect((export["accounts"] as? [[String: String]])?.first?["balance"] == "4820.35")
        #expect((export["accounts"] as? [[String: String]])?.first?["kind"] == "current")
        #expect(export["settings"] as? [String: String] == ["language": "de"])
        #expect((export["usageCounts"] as? [String: [String: Int]])?["2026-12-02"] == ["screen.home": 3])
    }

    @Test func budgetsArePartOfIt() throws {
        let row = try #require((try object(sample([]))["budgets"] as? [[String: Any]])?.first)
        #expect(row["category"] as? String == "Rent")
        #expect(row["limit"] as? String == "1200.00")
        #expect(row["currency"] as? String == "AED")
        #expect(row["warnAtPercent"] as? Int == 85)
    }

    @Test func receiptsArePartOfIt() throws {
        let row = try #require((try object(sample([]))["receipts"] as? [[String: Any]])?.first)
        #expect(row["shop"] as? String == "Café Roma")
        #expect(row["total"] as? String == "10.66")
        #expect(row["currency"] as? String == "USD")
        #expect(row["date"] as? String == "2026-12-02")
        #expect(row["transactionId"] as? String == "t1")
    }

    /// A JSON number may be read back as a Double, and then 0.1 is not 0.1.
    @Test(arguments: ["-12.50", "0.10", "1234567.89", "0.00", "5.00"])
    func amountsAreExactText(amount: String) throws {
        let export = try object(sample([transaction("t1", amount, .aed)]))
        let row = try #require((export["transactions"] as? [[String: Any]])?.first)
        #expect(row["amount"] as? String == amount)
        #expect(row["currency"] as? String == "AED")
        #expect(row["category"] as? String == "Groceries")
        #expect(row["description"] as? String == "Card payment 4711")
        #expect(row["bookedAt"] as? String == "2026-12-02T10:30:00Z")
        #expect(row["note"] as? String == "Paid by Sam")
        #expect(row["tags"] as? [String] == ["family", "عيد"])
    }

    @Test func saysWhenSomethingIsMissing() throws {
        #expect(try object(sample([]))["complete"] as? Bool == true)
        #expect(try object(sample([], isComplete: false))["complete"] as? Bool == false)
        #expect(try object(sample([], isStale: true))["fromSavedCopy"] as? Bool == true)
    }

    @Test func aStrangeMerchantNameStaysText() throws {
        let name = #"","amount":"999" </script> \u0000"#
        let export = try object(sample([transaction("t1", "-1.00", merchant: name)]))
        let rows = try #require(export["transactions"] as? [[String: Any]])
        #expect(rows.count == 1)
        #expect(rows.first?["merchant"] as? String == name)
        #expect(rows.first?["amount"] as? String == "-1.00")
    }
}

struct ExportPDFTests {
    private func document(_ data: PersonalData, _ language: String) throws -> PDFDocument {
        let bytes = ExportPDF.data(
            data, exportedAt: moment("2026-12-24T08:00:00Z"), locale: Locale(identifier: language), timeZone: .gmt
        )
        return try #require(PDFDocument(data: bytes))
    }

    @Test(arguments: ["en", "ar", "de"])
    func canBeReadInEveryLanguage(language: String) throws {
        let text = try #require(try document(sample([transaction("t1", "-12.50")]), language).string)
        #expect(text.contains("demo@moneta.test"))
        #expect(text.contains("Rewe"))
        #expect(text.contains("Paid by Sam"), "What the person wrote is missing")
        #expect(text.contains("family"))
        #expect(text.contains("Miete"), "The budget is missing")
        #expect(!text.contains("privacy."), "A text is missing")
        #expect(text.contains("Lebensmittel"), "The PDF uses the category's name in the language of the app")
    }

    /// Attached to the test result, for a person to look at.
    @Test(arguments: ["en", "ar", "de"])
    func keepsASampleToLookAt(language: String) throws {
        let shops = ["Rewe", "كارفور", "Müller Drogerie am Hauptbahnhof Frankfurt", "7 Eleven"]
        let rows = (1...60).map { transaction("t\($0)", "-\($0 * 37).50", merchant: shops[$0 % 4]) }
        let bytes = ExportPDF.data(
            sample(rows, isComplete: false), exportedAt: moment("2026-12-24T08:00:00Z"),
            locale: Locale(identifier: language), timeZone: .gmt
        )
        Attachment.record(bytes, named: "export-\(language).pdf")
        #expect(PDFDocument(data: bytes)?.pageCount ?? 0 > 1)
    }

    @Test func germanUsesGermanNumbers() throws {
        let text = try #require(try document(sample([transaction("t1", "-1234.50")]), "de").string)
        #expect(text.contains("1.234,50"))
    }

    /// The last row must not fall off the page.
    @Test func everyRowIsOnAPage() throws {
        let rows = (1...300).map { transaction("t\($0)", "-1.00", merchant: "Shop \($0)!") }
        let pdf = try document(sample(rows), "en")
        let text = try #require(pdf.string)
        #expect(pdf.pageCount > 3)
        for number in 1...300 { #expect(text.contains("Shop \(number)!")) }
    }

    @Test func aVeryLongNameTakesOneLine() throws {
        let long = String(repeating: "Very long shop name ", count: 30)
        let pdf = try document(sample([transaction("t1", "-1.00", merchant: long)]), "en")
        #expect(pdf.pageCount == 1)
        let text = try #require(pdf.string)
        #expect(text.contains("1.00"))
        #expect(text.components(separatedBy: "Very long").count < 5, "The name was not cut")
    }

    @Test func saysOnTheFirstPageWhenRowsAreMissing() throws {
        let missing = PrivacyStrings.string("privacy.pdf.incomplete", locale: Locale(identifier: "en"))
        #expect(try document(sample([], isComplete: false), "en").string?.contains(missing.prefix(20)) == true)
        #expect(try document(sample([]), "en").string?.contains(missing.prefix(20)) == false)
    }
}

struct ExportFilesTests {
    private let folder = URL.temporaryDirectory.appending(path: "export-tests-\(UUID().uuidString)")

    @Test func writesBothFilesAndRemovesThemAgain() throws {
        let files = ExportFiles(folder: folder)
        let written = try files.write(json: Data("{}".utf8), pdf: Data("%PDF".utf8), day: "2026-12-24")
        #expect(written.json.lastPathComponent == "Moneta-2026-12-24.json")
        #expect(written.pdf.lastPathComponent == "Moneta-2026-12-24.pdf")
        #expect(try Data(contentsOf: written.json) == Data("{}".utf8))
        files.removeAll()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        files.removeAll()
    }

    @Test func aNewExportReplacesTheOldOne() throws {
        let files = ExportFiles(folder: folder)
        _ = try files.write(json: Data(), pdf: Data(), day: "2026-12-23")
        _ = try files.write(json: Data(), pdf: Data(), day: "2026-12-24")
        #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).count == 2)
        files.removeAll()
    }
}

@MainActor
struct ExportViewModelTests {
    private let folder = URL.temporaryDirectory.appending(path: "export-tests-\(UUID().uuidString)")

    private func make(_ source: @escaping PersonalDataSource) -> ExportViewModel {
        ExportViewModel(export: ExportDataUseCase(
            source: source, drawPDF: { _, _, _ in Data("%PDF".utf8) }, files: ExportFiles(folder: folder)
        ))
    }

    @Test func readyFilesAreRemovedWhenThePersonLeaves() async throws {
        let model = make { sample([transaction("t1", "-1.00")]) }
        await model.export(locale: Locale(identifier: "en"))
        guard case let .ready(result) = model.state else { Issue.record("Not ready"); return }
        #expect(FileManager.default.fileExists(atPath: result.pdf.path))
        #expect(result.isComplete)
        model.discard()
        #expect(model.state == .idle)
        #expect(!FileManager.default.fileExists(atPath: result.pdf.path))
    }

    @Test func aFailureLeavesNoFile() async {
        let model = make { throw AppError.offline }
        await model.export(locale: Locale(identifier: "en"))
        #expect(model.state == .failed)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    /// Leaving while it loads must not bring the files back later.
    @Test(.timeLimit(.minutes(1)))
    func leavingWhileItLoadsWritesNothing() async {
        let (gate, open) = AsyncStream.makeStream(of: Void.self)
        let model = make { for await _ in gate { break }; return sample([]) }
        let running = Task { await model.export(locale: Locale(identifier: "en")) }
        while model.state != .preparing { await Task.yield() }
        model.discard()
        open.yield()
        await running.value
        #expect(model.state == .idle)
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    @Test func missingRowsAreSaid() async {
        let model = make { sample([], isComplete: false) }
        await model.export(locale: Locale(identifier: "en"))
        guard case let .ready(result) = model.state else { Issue.record("Not ready"); return }
        #expect(!result.isComplete)
    }

    /// Leaving stops the work too, so that coming back does not run two at once.
    @Test(.timeLimit(.minutes(1)))
    func leavingStopsTheWork() async {
        let (stopped, stop) = AsyncStream.makeStream(of: Bool.self)
        let model = make {
            do { try await Task.sleep(for: .seconds(60)) } catch { stop.yield(true); throw error }
            return sample([])
        }
        let running = Task { await model.export(locale: Locale(identifier: "en")) }
        while model.state != .preparing { await Task.yield() }
        await Task.yield()
        model.discard()
        for await _ in stopped { break }
        await running.value
        #expect(model.state == .idle)
    }

    @Test func voiceOverHearsWhatIsMissing() {
        let file = URL(filePath: "/x")
        let english = Locale(identifier: "en")
        func said(_ isComplete: Bool, _ isStale: Bool) -> String? {
            let result = ExportResult(json: file, pdf: file, isComplete: isComplete, isStale: isStale)
            return PrivacyStrings.announcement(.ready(result), locale: english)
        }
        #expect(said(true, false) == "Your export is ready")
        #expect(said(false, false)?.contains("missing") == true)
        #expect(said(true, true)?.contains("saved on this phone") == true)
        #expect(PrivacyStrings.announcement(.preparing, locale: english) == nil)
    }
}

struct ExportDayTests {
    /// Just after midnight at home it is still yesterday in London.
    @Test func theNameOfTheFileHasTheDayOfThePerson() async throws {
        var useCase = ExportDataUseCase(source: { sample([]) }, drawPDF: { _, _, _ in Data() })
        useCase.now = { moment("2026-12-24T22:30:00Z") }
        useCase.timeZone = try #require(TimeZone(identifier: "Africa/Cairo"))
        #expect(try await useCase.prepare(locale: Locale(identifier: "en")).day == "2026-12-25")
    }
}
