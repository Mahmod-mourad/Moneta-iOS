import XCTest

/// Scrolls 10,000 rows in the UIKit list and in the SwiftUI one (ADR 011).
/// Slow, so it only runs when asked: `TEST_RUNNER_MEASURE_SCROLL=1`.
@MainActor
final class ScrollPerformanceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MEASURE_SCROLL"] == "1", "Set MEASURE_SCROLL=1")
    }

    func testScrollCollectionView() {
        measureScroll(arguments: [])
    }

    func testScrollSwiftUIList() {
        measureScroll(arguments: ["-swiftUIList"])
    }

    /// The charts of a year. The same work with 120 and with 10,000 transactions means that scrolling does not depend on them.
    func testScrollReportOfFewRows() { measureReport(rows: 120) }

    func testScrollReportOfManyRows() { measureReport(rows: 10_000) }

    private func measureReport(rows: Int) {
        let app = launchSignedIn(extra: ["-standInReports", "-standInRows", "\(rows)"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        let entry = app.buttons["reports.entry"]
        for _ in 0..<8 where !(entry.exists && entry.isHittable) { app.swipeUp(velocity: .slow) }
        entry.tap()
        XCTAssertTrue(app.segmentedControls["reports.currency"].waitForExistence(timeout: 120), "No report")
        let year = String(Calendar(identifier: .gregorian).component(.year, from: .now))
        let start = Date()
        app.buttons["Year"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts[year].firstMatch.waitForExistence(timeout: 60), "No year")
        print("REPORT_SCROLL|\(rows)|year shown after \(Date().timeIntervalSince(start)) s")
        // Many more salaries than with 120 rows, or the rows are not in the report.
        let income = app.descendants(matching: .any)["reports.income"].firstMatch
        XCTAssertTrue(income.waitForExistence(timeout: 10))
        print("REPORT_SCROLL|\(rows)|\(income.label)")
        shot("08-scroll-\(rows)")
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        measure(metrics: [XCTCPUMetric(application: app), XCTMemoryMetric(application: app)], options: options) {
            for _ in 0..<2 { app.swipeUp(velocity: .fast) }
            for _ in 0..<2 { app.swipeDown(velocity: .fast) }
        }
    }

    private func measureScroll(arguments: [String]) {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-standInRows", "10000"
        ] + arguments
        app.launch()
        signIn(app)
        app.tabBars.buttons["Transactions"].tap()
        loadWholeHistory(app)
        let options = XCTMeasureOptions()
        options.iterationCount = 5
        let metrics: [any XCTMetric] = [
            XCTCPUMetric(application: app),
            XCTMemoryMetric(application: app),
            XCTOSSignpostMetric.scrollDecelerationMetric
        ]
        measure(metrics: metrics, options: options) {
            for _ in 0..<4 { app.swipeUp(velocity: .fast) }
        }
    }

    /// Sorting by oldest makes the app load every page. The first row is then the last one made.
    private func loadWholeHistory(_ app: XCUIApplication) {
        app.buttons["Filter and sort"].tap()
        app.buttons.matching(NSPredicate(format: "label CONTAINS 'Sort'")).firstMatch.tap()
        app.buttons["Oldest first"].tap()
        app.buttons["Apply"].tap()
        let oldest = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Shop 9999'")).firstMatch
        XCTAssertTrue(oldest.waitForExistence(timeout: 120), "The history never finished loading")
    }
}
