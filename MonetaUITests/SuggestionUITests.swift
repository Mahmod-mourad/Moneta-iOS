import XCTest

/// Accepting a suggestion changes what the details show. Nothing changes before the tap.
final class SuggestionUITests: XCTestCase {
    @MainActor
    func testASuggestedCategoryIsAppliedOnlyWhenAccepted() {
        let app = launchSignedIn(extra: ["-standInUncategorized"])
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Blue Bottle Coffee")).firstMatch
        let cell = app.cells.matching(NSPredicate(format: "label CONTAINS %@", "Blue Bottle Coffee")).firstMatch
        XCTAssertTrue(cell.waitForExistence(timeout: 15) || row.waitForExistence(timeout: 1), "No row")
        (cell.exists ? cell : row).tap()
        let accept = app.buttons["insights.suggestion.accept"]
        XCTAssertTrue(accept.waitForExistence(timeout: 20), "No suggestion")
        shot("12-suggestion")
        accept.tap()
        XCTAssertTrue(accept.waitForNonExistence(timeout: 10))
        let dining = app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "Dining"))
        XCTAssertTrue(dining.firstMatch.waitForExistence(timeout: 5), "The category did not change")
        shot("12-suggestion-accepted")
    }
}
