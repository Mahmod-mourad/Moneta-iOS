import XCTest

/// The app is closed while a transfer has no answer. The next start has to know about it.
@MainActor
final class TransferRestartUITests: XCTestCase {
    private let folder = UUID().uuidString

    override func setUp() {
        continueAfterFailure = false
    }

    private func launch(mode: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-uiTestingScenario", "ownerAlwaysPasses", "-uiTestingFolder", folder, "-standInTransfer", mode
        ]
        app.launch()
        signIn(app)
        return app
    }

    private func text(_ app: XCUIApplication, _ content: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", content)).firstMatch
    }

    private func send(_ app: XCUIApplication) {
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 15))
        app.tabBars.buttons["Transfer"].tap()
        XCTAssertTrue(app.textFields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "No review screen")
        app.buttons["transfer.confirm"].tap()
    }

    /// The bank of the second launch is a new one that never saw the key, so nothing may leave before the tap.
    func testATransferWithoutAnAnswerIsStillThereAfterARestart() {
        let app = launch(mode: "unknownForever")
        send(app)
        XCTAssertTrue(text(app, "cannot confirm this transfer").waitForExistence(timeout: 20))
        app.terminate()

        let again = launch(mode: "ok")
        XCTAssertTrue(text(again, "4,820.35").waitForExistence(timeout: 15), "Something was sent without a tap")
        shot("16-restart-home")
        again.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(text(again, "cannot confirm this transfer").waitForExistence(timeout: 10), "It was forgotten")
        XCTAssertTrue(text(again, "Alex Example").exists, "It does not say which transfer")
        XCTAssertFalse(again.buttons["transfer.review"].exists, "A new transfer could take its place")
        shot("16-restart-unknown")
        again.buttons["transfer.checkStatus"].tap()
        XCTAssertTrue(text(again, "Transfer completed").waitForExistence(timeout: 25), "It was not sent after the tap")
        again.terminate()

        let last = launch(mode: "ok")
        XCTAssertTrue(text(last, "Main Account").waitForExistence(timeout: 15))
        last.tabBars.buttons.element(boundBy: 2).tap()
        XCTAssertTrue(last.buttons["transfer.review"].waitForExistence(timeout: 10), "It came back after the answer")
    }
}
