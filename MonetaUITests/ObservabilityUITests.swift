import XCTest

/// Flags turn features off in the running app, and a real transfer leaves only a count behind.
@MainActor
final class ObservabilityUITests: XCTestCase {
    func testFlagsRemoveBothFeaturesAndTheSwitch() {
        let app = launchSignedIn(extra: [
            "-standInUncategorized", "-flagOff", "askMoneta", "-flagOff", "categorySuggestions"
        ])
        XCTAssertTrue(app.buttons["budgets.entry"].waitForExistence(timeout: 15), "Home did not load")
        XCTAssertFalse(app.buttons["insights.entry"].exists, "Ask Moneta is still on Home")
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS %@", "Blue Bottle Coffee")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row")
        row.tap()
        XCTAssertFalse(app.buttons["insights.suggestion.accept"].waitForExistence(timeout: 6), "Still suggested")
        app.tabBars.buttons.element(boundBy: 3).tap()
        XCTAssertTrue(app.switches.firstMatch.waitForExistence(timeout: 10), "Settings did not load")
        XCTAssertFalse(app.switches["insights.ai.toggle"].exists, "A switch that controls nothing")
    }

    func testATransferIsCountedWithoutItsDetails() {
        let app = launchSignedIn(extra: ["-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", "ok"])
        app.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(app.textFields.firstMatch.waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review")
        app.buttons["transfer.confirm"].tap()
        let done = app.descendants(matching: .any)
            .matching(NSPredicate(format: "label CONTAINS 'Transfer completed'")).firstMatch
        XCTAssertTrue(done.waitForExistence(timeout: 30), "The transfer never completed")

        app.tabBars.buttons.element(boundBy: 3).tap()
        let open = app.buttons["diagnostics.open"]
        XCTAssertTrue(open.waitForExistence(timeout: 10))
        for _ in 0..<8 where !open.isHittable || open.frame.maxY > app.tabBars.firstMatch.frame.minY { app.swipeUp() }
        open.tap()
        let counted = app.descendants(matching: .any)["diagnostics.transfer.completed"].firstMatch
        XCTAssertTrue(counted.waitForExistence(timeout: 10), "The transfer was not counted")
        XCTAssertTrue(counted.label.hasSuffix("1"), counted.label)
        for detail in ["Alex", "DE89", "100", "Rent"] {
            let found = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", detail))
            XCTAssertEqual(found.count, 0, "\(detail) is on the diagnostics screen")
        }
        shot("13-diagnostics")
    }
}
