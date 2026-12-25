import XCTest

/// Reports with the stand-in server: 95 days of spending, salaries, refunds and transfers in euros, and some dollars.
@MainActor
final class ReportsUITests: XCTestCase {
    private func open(_ extra: [String] = [], language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(extra: ["-standInReports", "-standInBudgets", "-notificationsDenied"] + extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
            app.tabBars.buttons.element(boundBy: 0).tap()
        }
        let entry = app.buttons["reports.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "Home does not lead to reports")
        scroll(app, to: entry)
        entry.tap()
        return app
    }

    private func scroll(_ app: XCUIApplication, to element: XCUIElement) {
        for _ in 0..<25 where !(element.exists && element.isHittable) { app.swipeUp(velocity: .slow) }
    }

    func testAReportIsShownAndShared() {
        let app = open()
        let export = app.buttons["reports.export"]
        XCTAssertTrue(app.segmentedControls["reports.currency"].waitForExistence(timeout: 10), "Two currencies")
        shot("08-month")
        app.swipeUp()
        shot("08-month-2")
        scroll(app, to: export)
        shot("08-month-3")
        export.tap()
        let share = app.buttons["reports.share.pdf"]
        XCTAssertTrue(share.waitForExistence(timeout: 10), "No preview")
        XCTAssertTrue(app.buttons["reports.share.csv"].exists)
        sleep(1)
        shot("08-preview")
        app.buttons["reports.done"].tap()
        XCTAssertTrue(export.waitForExistence(timeout: 5))
        XCTAssertFalse(share.exists)
    }

    func testAnotherPeriodAndCurrency() {
        let app = open()
        let currency = app.segmentedControls["reports.currency"]
        XCTAssertTrue(currency.waitForExistence(timeout: 10))
        currency.buttons["USD"].tap()
        XCTAssertTrue(currency.buttons["USD"].isSelected)
        XCTAssertFalse(app.buttons["reports.next"].isEnabled, "The next month is in the future")
        app.buttons["reports.previous"].tap()
        XCTAssertTrue(app.buttons["reports.next"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["reports.next"].isEnabled)
        for _ in 0..<12 { app.buttons["reports.previous"].tap() }
        XCTAssertTrue(element(app, "Nothing in this period").waitForExistence(timeout: 10))
        shot("08-empty")
    }

    func testATapOnAChartChoosesAndStays() {
        let app = open()
        let callout = app.descendants(matching: .any)["reports.category.callout"].firstMatch
        XCTAssertTrue(callout.waitForExistence(timeout: 10))
        let before = callout.value as? String
        let chart = app.descendants(matching: .any)["reports.category.chart"].firstMatch
        chart.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap()
        sleep(1)
        XCTAssertNotEqual(callout.value as? String, before, "The tap chose nothing")
        shot("08-chosen")
    }

    func testAMissingTransactionGivesNoTotals() {
        let app = open(["-standInUnreadable"])
        XCTAssertTrue(element(app, "Not every transaction is here").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["reports.export"].exists)
        shot("08-incomplete")
    }

    func testSidewaysTheChartsStillFit() {
        let app = open()
        XCTAssertTrue(app.segmentedControls["reports.currency"].waitForExistence(timeout: 10))
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        sleep(2)
        let window = app.windows.firstMatch.frame
        for name in ["category", "months", "trend"] {
            let chart = app.descendants(matching: .any)["reports.\(name).chart"].firstMatch
            // On the page itself: sideways, swipes on the app and on coordinates do not arrive.
            for _ in 0..<15 where !isInView(chart, in: app) {
                // Slowly, or the page rolls past a whole chart.
                app.scrollViews.firstMatch.swipeUp(velocity: 150)
                sleep(1)
            }
            XCTAssertTrue(isInView(chart, in: app), "\(name) is not on screen")
            XCTAssertGreaterThanOrEqual(chart.frame.minX, window.minX, name)
            XCTAssertLessThanOrEqual(chart.frame.maxX, window.maxX, name)
            shot("08-landscape-\(name)")
        }
    }

    /// At least half of it is on screen. A chart has no point of its own to tap, so `isHittable` says nothing.
    private func isInView(_ chart: XCUIElement, in app: XCUIApplication) -> Bool {
        guard chart.exists else { return false }
        return chart.frame.intersection(app.windows.firstMatch.frame).height >= chart.frame.height / 2
    }

    func testInArabic() { look("ar", language: "العربية") }
    func testInGerman() { look("de", language: "Deutsch") }
    func testInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        look("dark")
    }

    func testWithTheLargestText() {
        look("large", extra: ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
    }

    private func look(_ name: String, language: String? = nil, extra: [String] = []) {
        continueAfterFailure = true
        let app = open(extra, language: language)
        XCTAssertTrue(app.segmentedControls["reports.currency"].waitForExistence(timeout: 10))
        let export = app.buttons["reports.export"]
        var isAtEnd = false
        for page in 1...20 where !isAtEnd {
            // Measured before the audit, which changes the text size for a moment. The page is shorter then and jumps back.
            let position = export.frame.minY
            shot("08-\(name)-\(page)")
            audit(app, "\(name) \(page)")
            isAtEnd = scroll(app, past: position, of: export)
        }
        // A chart under the finger must not hold the page.
        XCTAssertTrue(isAtEnd, "The page does not scroll to its end")
        export.tap()
        XCTAssertTrue(app.buttons["reports.share.pdf"].waitForExistence(timeout: 10))
        sleep(1)
        shot("08-preview-\(name)")
    }

    /// Scrolls on by most of a screen, measured at `mark`. True when the page has come to its end instead.
    private func scroll(_ app: XCUIApplication, past position: CGFloat, of mark: XCUIElement) -> Bool {
        var before = mark.frame.minY
        // Enough for the whole page, because the audit can leave it far above where it was.
        for _ in 0..<25 {
            app.swipeUp(velocity: .slow)
            sleep(1)
            let now = mark.frame.minY
            if now < position - 450 { return false }
            if abs(now - before) < 2 { return true }
            before = now
        }
        return false
    }

    private func audit(_ app: XCUIApplication, _ name: String) {
        // The numbers beside a chart are silent: each bar says its own. The bars themselves can be read as "ilili".
        ScreenAudit(app: app, screen: "reports \(name)", isArabic: name.hasPrefix("ar")) { word in
            word.allSatisfy { $0.isNumber || ".,K".contains($0) } || word.allSatisfy { "ilI|".contains($0) }
        }.run()
    }
}
