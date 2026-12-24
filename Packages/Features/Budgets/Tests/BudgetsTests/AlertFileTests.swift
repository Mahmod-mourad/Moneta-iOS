import Foundation
import Testing
@testable import Budgets

struct AlertFileTests {
    let url = URL.temporaryDirectory.appending(path: "alerts-\(UUID().uuidString)/alerts.json")
    let alert = BudgetAlert(category: "Dining", month: "2026-12", kind: .near)

    private func makeFolder() throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
    }

    /// The folder goes at a log out. A late check must not bring it back.
    @Test func aFolderThatIsGoneStaysGone() async throws {
        let file = AlertFile(url: url)
        await #expect(throws: (any Error).self) { try await file.remember([alert]) }
        #expect(!FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path))
    }

    @Test func choicesAndAlertsAreThereAfterARelaunch() async throws {
        try makeFolder()
        var settings = AlertSettings()
        settings.isNearOn = false
        settings.quietHours = QuietHours(isOn: true, start: 60, end: 120)
        let file = AlertFile(url: url)
        try await file.save(settings)
        try await file.remember([alert])
        let again = AlertFile(url: url)
        #expect(await again.settings() == settings)
        #expect(await again.known() == [alert])
    }

    @Test func aDamagedFileStartsWithTheUsualChoices() async throws {
        try makeFolder()
        try Data("{".utf8).write(to: url)
        #expect(await AlertFile(url: url).settings() == AlertSettings())
    }

    @Test func aChoiceThatCannotBeSavedIsNotShown() async throws {
        // A file where the folder should be.
        try Data().write(to: url.deletingLastPathComponent())
        let file = AlertFile(url: url)
        await #expect(throws: (any Error).self) { try await file.save(AlertSettings(isNearOn: false)) }
        #expect(await file.settings() == AlertSettings())
    }

    @Test func eraseRemovesTheFile() async throws {
        try makeFolder()
        let file = AlertFile(url: url)
        try await file.remember([alert])
        await file.erase()
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(await file.known().isEmpty)
    }
}
