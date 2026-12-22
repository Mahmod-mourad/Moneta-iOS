import XCTest

/// How long the app takes to start.
/// Slow, so it only runs when asked: `TEST_RUNNER_MEASURE_PERF=1`.
@MainActor
final class LaunchPerformanceUITests: XCTestCase {
    override func setUpWithError() throws {
        continueAfterFailure = false
        try XCTSkipUnless(ProcessInfo.processInfo.environment["MEASURE_PERF"] == "1", "Set MEASURE_PERF=1")
    }

    private let arguments = ["-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]

    /// Time until the first screen is usable, on the sign-in screen (nothing is saved yet).
    func testLaunchTime() {
        let options = XCTMeasureOptions()
        options.iterationCount = 10
        measure(metrics: [XCTApplicationLaunchMetric()], options: options) {
            let app = XCUIApplication()
            app.launchArguments = arguments
            app.launch()
        }
    }
}
