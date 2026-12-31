import XCTest

/// The transfer flow against the stand-in bank. Each test picks how the bank behaves with
/// `-standInTransfer <mode>` (see `StandInTransfers`), so every failure can be forced.
@MainActor
final class TransfersUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    // MARK: Helpers

    private func launch(
        mode: String = "ok", scenario: String = "ownerAlwaysPasses", extra: [String] = []
    ) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = [
            "-uiTesting", "-AppleLanguages", "(en)", "-AppleLocale", "en_US",
            "-uiTestingScenario", scenario, "-standInTransfer", mode
        ] + extra
        app.launch()
        signIn(app)
        return app
    }

    private func text(_ app: XCUIApplication, _ content: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", content)).firstMatch
    }

    private func openTransfer(_ app: XCUIApplication, tab: String = "Transfer") {
        XCTAssertTrue(text(app, "Main Account").waitForExistence(timeout: 10) || tab != "Transfer")
        app.tabBars.buttons[tab].tap()
    }

    /// Fills the form with the valid IBAN from the registry and reaches the review.
    private func fillAndReview(
        _ app: XCUIApplication,
        amount: String = "100.00",
        iban: String = "DE89370400440532013000"
    ) {
        let fields = app.textFields
        XCTAssertTrue(fields.element(boundBy: 0).waitForExistence(timeout: 10), "No transfer form")
        for (index, value) in [amount, "Alex Example", iban, "Rent"].enumerated() {
            let field = fields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
        app.buttons["transfer.review"].tap()
    }

    private func confirm(_ app: XCUIApplication) {
        confirmTransfer(app)
    }

    private func homeBalance(_ app: XCUIApplication, contains amount: String, timeout: TimeInterval = 15) -> Bool {
        app.tabBars.buttons["Home"].tap()
        return text(app, amount).waitForExistence(timeout: timeout)
    }

    // MARK: Happy path

    func testATransferGoesThroughAndBalancesUpdate() {
        let app = launch()
        openTransfer(app)
        fillAndReview(app)
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10))
        XCTAssertTrue(text(app, "€100.00").exists, "The review does not show the amount")
        XCTAssertTrue(text(app, "Alex Example").exists)
        shot("04-review-en-light")
        confirm(app)
        XCTAssertTrue(text(app, "being processed").waitForExistence(timeout: 10), "No pending state")
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 20), "It never completed")
        settledShot("04-completed-en-light")
        XCTAssertTrue(homeBalance(app, contains: "4,720.35"), "Home still shows the old balance")
        app.tabBars.buttons["Transactions"].tap()
        XCTAssertTrue(text(app, "Blue Bottle").waitForExistence(timeout: 10), "The list is gone after the transfer")
    }

    func testTappingConfirmManyTimesSendsOneTransfer() {
        let app = launch()
        openTransfer(app)
        fillAndReview(app)
        let button = app.buttons["transfer.confirm"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        let center = button.frame
        let origin = app.coordinate(withNormalizedOffset: .zero)
        // Tap fast, but only while the confirm button is still on screen. Once the result shows, the
        // same spot holds "New transfer", and a late tap there would leave the screen we want to read.
        for _ in 0 ..< 6 where button.exists {
            origin.withOffset(CGVector(dx: center.midX, dy: center.midY)).tap()
        }
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 25))
        XCTAssertTrue(homeBalance(app, contains: "4,720.35"), "The money left more than once")
        XCTAssertFalse(text(app, "4,620.35").exists)
    }

    // MARK: A phone that the bank does not know

    func testANewPhoneAsksForThePasswordOnce() {
        let app = launch(extra: ["-standInNewPhone"])
        openTransfer(app)
        fillAndReview(app)
        XCTAssertTrue(text(app, "Approve transfers on this iPhone").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["transfer.confirm"].exists, "It could be confirmed without the password")
        let password = app.secureTextFields["Password"]
        password.tap()
        password.typeText("wrong")
        app.buttons["transfer.approval.submit"].tap()
        XCTAssertTrue(text(app, "The password is wrong").waitForExistence(timeout: 10))
        settledShot("16-new-phone-wrong-password-en-light")
        password.tap()
        password.press(forDuration: 1.2)
        if app.menuItems["Select All"].waitForExistence(timeout: 2) { app.menuItems["Select All"].tap() }
        password.typeText("moneta-demo-pass")
        app.buttons["transfer.approval.submit"].tap()
        confirm(app)
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 25))
        app.buttons["transfer.new"].tap()
        fillAndReview(app)
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10), "It asked for the password twice")
    }

    // MARK: The form

    func testABadIBANIsCaughtOnThePhone() {
        let app = launch()
        openTransfer(app)
        fillAndReview(app, iban: "DE89370400440532013001")
        XCTAssertTrue(text(app, "This IBAN is not valid").waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["transfer.confirm"].exists, "It went on with a wrong checksum")
        shot("04-form-error-en-light")
    }

    // MARK: Forced failures

    func testInsufficientFundsKeepsTheFormToBeFixed() {
        let app = launch(mode: "insufficient")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "balance is too low").waitForExistence(timeout: 10))
        settledShot("04-insufficient-en-light")
        app.buttons["transfer.backToEdit"].tap()
        XCTAssertEqual(app.textFields.element(boundBy: 1).value as? String, "Alex Example", "The form lost its fields")
    }

    func testTheBankSaysTheIBANIsInvalid() {
        let app = launch(mode: "invalidIBAN")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "bank says this IBAN is not valid").waitForExistence(timeout: 10))
    }

    func testOverTheLimit() {
        let app = launch(mode: "limit")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "over the transfer limit").waitForExistence(timeout: 10))
    }

    func testAChangedBalanceAsksToConfirmAgain() {
        let app = launch(mode: "conflictOnce")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "balance changed").waitForExistence(timeout: 10), "No conflict notice")
        settledShot("04-conflict-en-light")
        XCTAssertTrue(app.buttons["transfer.confirm"].exists, "It did not wait for a new confirmation")
        confirm(app)
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 25))
    }

    func testALostAnswerNeverCreatesASecondTransfer() {
        let app = launch(mode: "lostResponseOnce")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 30), "It never settled")
        XCTAssertTrue(homeBalance(app, contains: "4,720.35"), "The balance did not move exactly once")
        XCTAssertFalse(text(app, "4,620.35").exists)
    }

    func testWhenNobodyKnowsTheOutcomeTheFormIsLocked() {
        let app = launch(mode: "unknownForever")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "cannot confirm this transfer").waitForExistence(timeout: 20))
        settledShot("04-unknown-en-light")
        app.buttons["transfer.checkStatus"].tap()
        XCTAssertTrue(text(app, "Could not reach the bank").waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["transfer.new"].exists, "It offered a new transfer while this one is unknown")
    }

    func testADeclinedTransferGivesTheMoneyBack() {
        let app = launch(mode: "declined")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "declined this transfer").waitForExistence(timeout: 25))
        settledShot("04-declined-en-light")
        XCTAssertTrue(homeBalance(app, contains: "4,820.35"), "The money did not come back")
    }

    func testNoPasscodeMeansNoTransfer() {
        let app = launch(scenario: "noPasscode")
        openTransfer(app)
        fillAndReview(app)
        XCTAssertTrue(text(app, "Set up Face ID or Touch ID").waitForExistence(timeout: 10))
        XCTAssertFalse(app.buttons["transfer.confirm"].exists, "It offers to confirm on a phone that cannot")
        XCTAssertTrue(app.buttons["transfer.approval.retry"].exists)
    }

    func testFaceIDThatFailsSendsNothing() {
        let app = launch(scenario: "ownerAlwaysFails")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "did not recognise you").waitForExistence(timeout: 10))
        XCTAssertTrue(homeBalance(app, contains: "4,820.35"))
    }
}

/// The screenshot tests are an extension so the class stays under the body length limit.
extension TransfersUITests {
    // MARK: The empty form and the sending state

    /// Screens cross-fade, so a picture taken the moment the words appear can show two screens at once.
    func settledShot(_ name: String) {
        Thread.sleep(forTimeInterval: 1.5)
        shot(name)
    }

    func testTheEmptyFormAndTheSendingState() {
        // Every answer takes two seconds, so "Sending" stays on screen long enough to be seen.
        let app = launch(extra: ["-standInDelay", "2"])
        openTransfer(app)
        XCTAssertTrue(app.buttons["transfer.review"].waitForExistence(timeout: 15), "No transfer form")
        shot("04-form-en-light")
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "Sending your transfer").waitForExistence(timeout: 10), "No sending state")
        shot("04-sending-en-light")
        XCTAssertTrue(text(app, "Transfer completed").waitForExistence(timeout: 40), "It never completed")
    }

    /// A bank that never settles, so the pending screen stays put long enough for a clean picture.
    func testPendingInEnglish() {
        let app = launch(mode: "stayPending")
        openTransfer(app)
        fillAndReview(app)
        confirm(app)
        XCTAssertTrue(text(app, "being processed").waitForExistence(timeout: 25), "No pending state")
        settledShot("04-pending-en-light")
        XCTAssertFalse(text(app, "Transfer completed").exists, "It settled although the bank never settles")
    }

    // MARK: Arabic

    private func openArabicTransfer(_ app: XCUIApplication) {
        app.tabBars.buttons["Settings"].tap()
        app.buttons["العربية"].tap()
        app.tabBars.buttons.element(boundBy: 2).tap()
    }

    private func fillArabicForm(_ app: XCUIApplication) {
        let fields = app.textFields
        XCTAssertTrue(fields.element(boundBy: 0).waitForExistence(timeout: 10))
        for (index, value) in ["100.00", "Alex Example", "DE89370400440532013000", "Rent"].enumerated() {
            let field = fields.element(boundBy: index)
            field.tap()
            field.typeText(value)
        }
    }

    /// Switches to Arabic like a person would, fills the form, confirms, and waits for `element`.
    private func arabicRun(
        mode: String, waitFor element: String, name: String, label: String? = nil, settle: TimeInterval = 0
    ) {
        let app = launch(mode: mode)
        openArabicTransfer(app)
        fillArabicForm(app)
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10))
        confirmTransfer(app)
        XCTAssertTrue(app.descendants(matching: .any)[element].waitForExistence(timeout: 30), "No \(name)")
        // Several result screens share an identifier, so a state that matters also waits for its own words.
        if let label { XCTAssertTrue(text(app, label).waitForExistence(timeout: 30), "No words for \(name)") }
        // Screens cross-fade, and the review screen has the confirm button before and after a price change.
        if settle > 0 { Thread.sleep(forTimeInterval: settle) }
        shot(name)
    }

    func testPendingInArabic() {
        arabicRun(
            mode: "stayPending",
            waitFor: "transfer.result",
            name: "04-pending-ar",
            label: "قيد المعالجة",
            settle: 1.5
        )
    }

    func testUnknownOutcomeInArabic() {
        arabicRun(mode: "unknownForever", waitFor: "transfer.checkStatus", name: "04-unknown-ar")
    }

    func testDeclinedInArabic() {
        arabicRun(
            mode: "declined",
            waitFor: "transfer.new",
            name: "04-declined-ar",
            label: "رفض البنك هذا التحويل",
            settle: 1.5
        )
    }

    func testAChangedPriceInArabic() {
        arabicRun(mode: "conflictOnce", waitFor: "transfer.confirm", name: "04-conflict-ar", settle: 3)
    }

    func testANewPhoneInArabic() {
        let app = launch(extra: ["-standInNewPhone"])
        openArabicTransfer(app)
        fillArabicForm(app)
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.approval.submit"].waitForExistence(timeout: 10), "No password step")
        settledShot("16-new-phone-ar")
        XCTAssertFalse(app.buttons["transfer.confirm"].exists)
    }

    func testTheFlowInArabic() {
        // Signs in with the English keyboard, then switches the language as a person would.
        let app = launch()
        openArabicTransfer(app)
        XCTAssertTrue(app.textFields.element(boundBy: 0).waitForExistence(timeout: 10))
        shot("04-form-ar")
        fillArabicForm(app)
        app.buttons["transfer.review"].tap()
        XCTAssertTrue(app.buttons["transfer.confirm"].waitForExistence(timeout: 10))
        shot("04-review-ar")
        confirmTransfer(app)
        XCTAssertTrue(text(app, "تم التحويل").waitForExistence(timeout: 25), "Not completed in Arabic")
        settledShot("04-result-ar")
    }
}
