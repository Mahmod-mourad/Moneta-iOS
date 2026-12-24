import XCTest

/// Turning the model off in Settings: the Ask screen says so, and fixed questions still work.
final class AISettingUITests: XCTestCase {
    @MainActor
    func testTurningTheModelOffIsExplainedAndTheRulesStillAnswer() {
        let app = launchSignedIn()
        app.tabBars.buttons.element(boundBy: 3).tap()
        let toggle = app.switches["insights.ai.toggle"].firstMatch
        XCTAssertTrue(toggle.waitForExistence(timeout: 10), "No switch in Settings")
        XCTAssertEqual(toggle.value as? String, "1")
        // The switch itself is at the trailing edge of the row.
        toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        let off = expectation(for: NSPredicate(format: "value == %@", "0"), evaluatedWith: toggle)
        wait(for: [off], timeout: 5)
        shot("12-ai-off-settings")

        app.tabBars.buttons.element(boundBy: 0).tap()
        openAsk(app)
        ask(app, "what did my flat cost me")
        let reason = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "turned off in Moneta"))
        XCTAssertTrue(reason.firstMatch.waitForExistence(timeout: 15), "Nothing says why")
        shot("12-ai-off-ask")

        let field = app.textFields.firstMatch
        // At the end of the text, so that deleting removes all of it.
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.97, dy: 0.5)).tap()
        field.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 40))
        field.typeText("how much did I spend on restaurants in December\n")
        let figure = app.staticTexts["insights.figure"]
        XCTAssertTrue(figure.waitForExistence(timeout: 15), "The rules did not answer")
        XCTAssertTrue(figure.label.contains("540"), "Wrong total: \(figure.label)")
    }

    @MainActor
    private func openAsk(_ app: XCUIApplication) {
        let entry = app.buttons["insights.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 15), "No way to Ask on Home")
        if !entry.isHittable { app.swipeUp() }
        entry.tap()
    }

    @MainActor
    private func ask(_ app: XCUIApplication, _ question: String) {
        let field = app.textFields.firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.tap()
        field.typeText(question + "\n")
    }
}
