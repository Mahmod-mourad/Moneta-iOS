import XCTest

/// The pictures in the README, with the history of the "Moneta Demo" scheme.
@MainActor
final class ReadmePicturesUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
        XCUIDevice.shared.appearance = .light
    }

    private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }

    private func launch(_ transfer: String) -> XCUIApplication {
        launchSignedIn(extra: ["-standInDemo", "-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", transfer])
    }

    func testHomeTransactionsAndALostAnswer() {
        let app = launch("unknownForever")
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 15), "No accounts")
        sleep(2)
        shot("readme-home")
        app.tabBars.buttons["Transactions"].tap()
        let shops = NSPredicate(format: "label CONTAINS 'REWE' OR label CONTAINS 'Lidl' OR label CONTAINS 'BVG'")
        XCTAssertTrue(
            app.descendants(matching: .any).matching(shops).firstMatch.waitForExistence(timeout: 15),
            "Not the history of the demo"
        )
        sleep(1)
        shot("readme-transactions")
        app.tabBars.buttons["Transfer"].tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["85.00", "Omar Saleh", "DE89370400440532013000", "Dinner"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review")
        app.buttons["transfer.confirm"].tap()
        XCTAssertTrue(text(app, "Check status").waitForExistence(timeout: 40), "The outcome is known")
        shot("readme-unknown")
    }

    func testAReportInArabic() {
        let app = launch("ok")
        app.tabBars.buttons.element(boundBy: 3).tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 0).tap()
        let entry = app.buttons["reports.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to the reports")
        for _ in 0..<6 where !entry.isHittable || entry.frame.maxY > app.tabBars.firstMatch.frame.minY { app.swipeUp() }
        entry.tap()
        sleep(4)
        shot("readme-report-ar")
    }
}
