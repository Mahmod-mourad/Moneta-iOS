import Foundation
import Testing
@testable import Budgets

struct AlertFileTests {
    let url = URL.temporaryDirectory.appending(path: "alerts-\(UUID().uuidString)/alerts.json")
    let alert = BudgetAlert(category: "Dining", month: "2026-12", kind: .near)

    @Test func choicesAndAlertsAreThereAfterARelaunch() async throws {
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
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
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
        let file = AlertFile(url: url)
        try await file.remember([alert])
        await file.erase()
        #expect(!FileManager.default.fileExists(atPath: url.path))
        #expect(await file.known().isEmpty)
    }
}
