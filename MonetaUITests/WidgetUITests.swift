import XCTest

/// The real widgets on the real Home Screen. Skipped unless `WIDGETS=1` is set, because it changes the simulator's Home
/// Screen and needs one without Moneta's widgets. Deleting the app removes the ones from an earlier run.
@MainActor
final class WidgetUITests: XCTestCase {
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() async throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["WIDGETS"] == "1", "Changes the simulator: set WIDGETS=1")
    }

    private func launch(language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(extra: ["-standInReports", "-standInBudgets", "-notificationsDenied", "-sharedGlance"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
        }
        return app
    }

    func testWidgetsShowTheNumbersAndHideThem() {
        let app = launch()
        sleep(4)
        XCUIDevice.shared.press(.home)
        sleep(2)
        add(page: 0)
        add(page: 1)
        shot("09-home")
        let hasNumber = NSPredicate(format: "label MATCHES '(?s).*€[0-9].*'")
        let amount = springboard.descendants(matching: .any).matching(hasNumber)
        XCTAssertTrue(amount.firstMatch.waitForExistence(timeout: 10), "No widget shows a number")
        app.activate()
        openSettings(app)
        let hide = app.switches["glance.hide.toggle"].firstMatch
        for _ in 0..<8 where !(hide.exists && hide.isHittable) { app.swipeUp(velocity: .slow) }
        shot("09-setting")
        hide.switches.firstMatch.tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(element(app, "Amount hidden").waitForExistence(timeout: 5), "Home still shows balances")
        shot("09-home-hidden")
        XCUIDevice.shared.press(.home)
        sleep(4)
        shot("09-widgets-hidden")
        let hidden = springboard.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Balances are hidden'"))
        XCTAssertGreaterThanOrEqual(hidden.count, 2, "A widget still shows its numbers")
    }

    /// A tap while the app is still coming back to the front is lost, so this waits until Settings is really chosen.
    private func openSettings(_ app: XCUIApplication) {
        XCTAssertTrue(app.wait(for: .runningForeground, timeout: 10))
        let settings = app.tabBars.buttons.element(boundBy: 3)
        for _ in 0..<5 where !settings.isSelected {
            settings.tap()
            sleep(1)
        }
        XCTAssertTrue(settings.isSelected, "Settings did not open")
    }

    /// Adds one of Moneta's widgets from the gallery.
    private func add(page: Int) {
        springboard.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.75)).press(forDuration: 2)
        let edit = springboard.buttons["Edit"].firstMatch
        XCTAssertTrue(edit.waitForExistence(timeout: 5), springboard.debugDescription)
        edit.tap()
        springboard.buttons["Add Widget"].firstMatch.tap()
        let search = springboard.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 10))
        search.tap()
        search.typeText("Moneta")
        sleep(2)
        shot("09-gallery-search")
        let found = springboard.descendants(matching: .any).matching(NSPredicate(format: "label == 'Moneta'"))
        found.allElementsBoundByIndex.last?.tap()
        sleep(2)
        for _ in 0..<(page == 0 ? 1 : 3) { springboard.swipeLeft(); sleep(1) }
        shot("09-gallery-\(page)")
        springboard.buttons.matching(NSPredicate(format: "label CONTAINS 'Add Widget'")).firstMatch.tap()
        sleep(2)
        XCUIDevice.shared.press(.home)
        sleep(1)
    }
}
