import XCTest

/// Moneta's shortcuts in the real Shortcuts app. Skipped unless `WIDGETS=1` is set, like `WidgetUITests`: it leaves the
/// app and depends on how Apple's app looks in this version of iOS.
@MainActor
final class ShortcutsUITests: XCTestCase {
    private let shortcuts = XCUIApplication(bundleIdentifier: "com.apple.shortcuts")
    /// Answers and questions of a shortcut are shown by the system, over every app.
    private let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["WIDGETS"] == "1", "Leaves the app: set WIDGETS=1")
    }

    func testShortcutsUseTheAppsNumbers() {
        let app = launchSignedIn(extra: ["-standInReports", "-standInBudgets", "-notificationsDenied", "-sharedGlance"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        sleep(4)
        XCUIDevice.shared.press(.home)
        openOwnShortcuts()
        shot("09-shortcuts")
        run("wallet.bifold", answer: "Your total balance is €11,386.57", picture: "09-shortcuts-balance")
        // How much depends on the day of the month. The newest payment is from today, so it is never nothing.
        let spending = run("chart.bar", answer: "You have spent €", picture: "09-shortcuts-spending")
        XCTAssertTrue(spending.contains("this month"), spending)
        XCTAssertFalse(spending.contains("€0.00"), spending)
        writeNote(in: app)
    }

    private func openOwnShortcuts() {
        shortcuts.launch()
        let welcome = shortcuts.buttons["Continue"].firstMatch
        if welcome.waitForExistence(timeout: 3) { welcome.tap() }
        let back = shortcuts.navigationBars["All Shortcuts"].buttons["BackButton"].firstMatch
        if back.waitForExistence(timeout: 3) { back.tap() }
        let own = shortcuts.buttons["Moneta"].firstMatch
        XCTAssertTrue(own.waitForExistence(timeout: 10), "Moneta is not in the Shortcuts app")
        own.tap()
        XCTAssertTrue(shortcuts.buttons["wallet.bifold"].firstMatch.waitForExistence(timeout: 10))
    }

    @discardableResult
    private func run(_ icon: String, answer: String, picture: String) -> String {
        shortcuts.buttons[icon].firstMatch.tap()
        let text = system.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", answer)).firstMatch
        XCTAssertTrue(text.waitForExistence(timeout: 20), "No answer: \(answer)")
        // The text is there before the answer has faded in.
        sleep(1)
        shot(picture)
        let sentence = text.label
        system.buttons["Done"].firstMatch.tap()
        XCTAssertTrue(text.waitForNonExistence(timeout: 10))
        return sentence
    }

    /// The text comes into the editor of the newest transaction, and is not saved by itself.
    private func writeNote(in app: XCUIApplication) {
        shortcuts.buttons["square.and.pencil"].firstMatch.tap()
        XCTAssertTrue(system.staticTexts["What should the note say?"].waitForExistence(timeout: 20))
        system.typeText("Lunch with Sara")
        // The keyboard has a "done" too.
        system.buttons.matching(NSPredicate(format: "label == 'Done'")).firstMatch.tap()
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 20), "The app did not open")
        let note = app.descendants(matching: .any).matching(NSPredicate(format: "value CONTAINS 'Lunch with Sara'"))
        XCTAssertTrue(note.firstMatch.waitForExistence(timeout: 15), "The text is not in the editor")
        shot("09-shortcuts-note")
    }
}
