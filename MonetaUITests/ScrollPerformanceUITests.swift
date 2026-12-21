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
