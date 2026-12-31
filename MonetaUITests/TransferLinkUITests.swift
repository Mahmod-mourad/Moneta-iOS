import XCTest

/// What a tap on the bank's push does. The stand-in bank gives its first transfer the id `trf_00001`.
@MainActor
final class TransferLinkUITests: XCTestCase {
    func testALinkOpensTheTransferThatWasSent() throws {
        let app = launchSignedIn(extra: ["-uiTestingScenario", "ownerAlwaysPasses", "-standInTransfer", "ok"])
        XCTAssertTrue(element(app, "Main Account").waitForExistence(timeout: 10))
        app.tabBars.buttons["Transfer"].tap()
        XCTAssertTrue(app.textFields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = app.textFields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
        confirmTransfer(app)
        XCTAssertTrue(element(app, "Transfer completed").waitForExistence(timeout: 20))
        app.tabBars.buttons["Home"].tap()

        app.open(try XCTUnwrap(URL(string: "moneta://transfers/trf_00001")))
        // Behind the first screen of the tab, so there is a way back to the form.
        XCTAssertTrue(app.navigationBars.buttons["Transfer"].waitForExistence(timeout: 10), "The link opened nothing")
        XCTAssertTrue(element(app, "Transfer completed").waitForExistence(timeout: 10))
        XCTAssertTrue(element(app, "Alex Example").exists)
        shot("19-sent-transfer")
        ScreenAudit(app: app, screen: "sent transfer", excuses: ScreenAudit.barButtons).run()
    }

    func testALinkToAnUnknownTransferSaysSo() throws {
        let app = launchSignedIn(extra: ["-standInTransfer", "ok"])
        XCTAssertTrue(element(app, "Main Account").waitForExistence(timeout: 10))
        app.open(try XCTUnwrap(URL(string: "moneta://transfers/trf_99999")))
        XCTAssertTrue(element(app, "Transfer not found").waitForExistence(timeout: 10))
        shot("19-unknown-transfer")
        ScreenAudit(app: app, screen: "unknown transfer", excuses: ScreenAudit.barButtons).run()
    }
}
