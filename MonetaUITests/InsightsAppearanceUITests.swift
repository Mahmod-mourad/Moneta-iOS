import XCTest

/// The Insights screens in dark mode, Arabic and the largest text, with Apple's accessibility audit.
/// The pictures are for a person to look at: the audit does not see everything.
@MainActor
final class InsightsAppearanceUITests: XCTestCase {
    private let large = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    override func setUp() async throws {
        continueAfterFailure = true
        // The simulator keeps the appearance of an earlier run that was stopped half way.
        XCUIDevice.shared.appearance = .light
    }

    override func tearDown() async throws {
        XCUIDevice.shared.appearance = .light
    }

    func testDarkMode() {
        XCUIDevice.shared.appearance = .dark
        visit(launch(), "dark")
    }

    func testArabic() {
        let app = launch()
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        visit(app, "ar")
    }

    func testGerman() {
        let app = launch()
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["Deutsch"].tap()
        visit(app, "de")
    }

    func testLargestText() {
        visit(launch(extra: large), "large")
    }

    private func launch(extra: [String] = []) -> XCUIApplication {
        launchSignedIn(extra: ["-standInMonths", "-standInUncategorized"] + extra)
    }

    private func visit(_ app: XCUIApplication, _ name: String) {
        app.tabBars.buttons.element(boundBy: 0).tap()
        let entry = app.buttons["insights.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to Ask on Home")
        reveal(entry, in: app)
        entry.tap()

        let summary = app.descendants(matching: .any)["insights.summary"].firstMatch
        XCTAssertTrue(summary.waitForExistence(timeout: 15), "No summary card")
        look(app, "12-look-ask-\(name)")
        app.swipeUp(velocity: .fast)
        app.swipeUp(velocity: .fast)
        look(app, "12-look-summary-\(name)")

        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Blue Bottle Coffee")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row to open")
        row.tap()
        let accept = app.buttons["insights.suggestion.accept"]
        if name == "large" { look(app, "12-look-details-large") }
        // The list only builds a row when it is near the screen, and at the largest size it is far down.
        for _ in 0..<6 where !accept.waitForExistence(timeout: 4) { app.swipeUp() }
        XCTAssertTrue(accept.exists, "No suggestion")
        XCTAssertTrue(app.staticTexts["insights.suggestion.title"].exists, "The card has no title")
        reveal(accept, in: app)
        look(app, "12-look-suggestion-\(name)")

        app.tabBars.buttons.element(boundBy: 3).tap()
        let toggle = app.switches["insights.ai.toggle"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "No switch")
        reveal(toggle, in: app)
        look(app, "12-look-settings-\(name)")
    }

    private func reveal(_ element: XCUIElement, in app: XCUIApplication) {
        for _ in 0..<6 where !element.isHittable || element.frame.maxY > app.tabBars.firstMatch.frame.minY {
            app.swipeUp()
        }
    }

    private func look(_ app: XCUIApplication, _ name: String) {
        // After a scroll the audit still finds texts without a name for a moment.
        sleep(2)
        shot(name)
        // The details are a list. `12-look-details-large` checks how their text grows.
        let isDetails = name.hasPrefix("12-look-suggestion") && !name.hasSuffix("large")
        ScreenAudit(app: app, screen: name, checksTextSize: !isDetails, isArabic: name.hasSuffix("ar")).run()
    }
}
