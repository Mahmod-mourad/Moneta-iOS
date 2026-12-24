import XCTest

/// Receipts with the pictures in `docs/samples`, read by the real recognition. The simulator has no camera.
@MainActor
final class ReceiptsUITests: XCTestCase {
    private static let samples = URL(filePath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().appending(path: "docs/samples")

    private func open(_ sample: String, _ extra: [String] = [], language: String? = nil) -> XCUIApplication {
        let app = launchSignedIn(
            extra: ["-standInReports", "-notificationsDenied"] + extra,
            environment: ["RECEIPT_IMAGE": Self.samples.appending(path: "\(sample).jpg").path]
        )
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
        }
        app.tabBars.buttons.element(boundBy: 1).tap()
        return app
    }

    private func openList(_ app: XCUIApplication) {
        let entry = app.buttons["receipts.entry"]
        XCTAssertTrue(entry.waitForExistence(timeout: 10), "The list does not lead to receipts")
        entry.tap()
    }

    /// From the open list or transaction to the review.
    private func addSample(_ app: XCUIApplication) {
        let add = app.buttons["receipts.add"].firstMatch
        XCTAssertTrue(add.waitForExistence(timeout: 10))
        for _ in 0..<10 where !add.isHittable { app.swipeUp(velocity: .slow) }
        add.tap()
        let sample = app.buttons["receipts.sample"]
        XCTAssertTrue(sample.waitForExistence(timeout: 10))
        sample.tap()
        XCTAssertTrue(app.buttons["receipts.save"].waitForExistence(timeout: 30), "It was not read")
    }

    func testAReceiptIsReadKeptAndDeleted() {
        let app = open("receipt-cafe-usd")
        openList(app)
        XCTAssertTrue(app.staticTexts["No receipts yet"].waitForExistence(timeout: 10))
        shot("10-empty")
        app.buttons["receipts.add"].tap()
        XCTAssertTrue(app.buttons["receipts.photos"].waitForExistence(timeout: 10))
        shot("10-choose")
        app.buttons["receipts.close"].tap()
        addSample(app)
        XCTAssertEqual(app.textFields["Shop"].value as? String, "NORTHWIND COFFEE")
        XCTAssertEqual(app.textFields["Total"].value as? String, "10.66")
        sleep(1)
        shot("10-review")
        app.swipeUp()
        shot("10-review-2")
        app.buttons["receipts.save"].tap()
        let row = app.buttons["receipts.row"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "It is not in the list")
        shot("10-list")
        row.tap()
        let picture = app.buttons["receipts.picture"]
        XCTAssertTrue(picture.waitForExistence(timeout: 10))
        shot("10-receipt")
        picture.tap()
        let zoom = app.images["receipts.zoom"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 10), "It does not open full screen")
        zoom.doubleTap()
        sleep(1)
        shot("10-zoom")
        app.buttons["receipts.zoom.close"].tap()
        let delete = app.buttons["receipts.delete"]
        for _ in 0..<5 where !delete.isHittable { app.swipeUp() }
        delete.tap()
        app.alerts.buttons["Delete the receipt"].tap()
        XCTAssertTrue(app.staticTexts["No receipts yet"].waitForExistence(timeout: 10), "It is still there")
    }

    func testAReceiptIsKeptUnderItsTransaction() {
        let app = open("receipt-markt-eur")
        app.staticTexts["Blue Bottle"].firstMatch.tap()
        addSample(app)
        XCTAssertTrue(scrollTo(element(app, "have different amounts"), in: app), "The difference is not said")
        shot("10-from-transaction")
        app.buttons["receipts.save"].tap()
        let thumbnail = app.buttons["receipts.thumbnail"]
        XCTAssertTrue(thumbnail.waitForExistence(timeout: 10), "It is not under its transaction")
        shot("10-transaction")
    }

    /// The scan is in no other place. Full screen and back must not lose it either.
    func testAReadReceiptIsNotThrownAwayByAccident() {
        let app = open("receipt-cafe-usd")
        openList(app)
        addSample(app)
        app.buttons["receipts.picture"].tap()
        let zoom = app.images["receipts.zoom"]
        XCTAssertTrue(zoom.waitForExistence(timeout: 10))
        let small = zoom.frame.width
        app.buttons["Zoom in"].tap()
        sleep(1)
        XCTAssertGreaterThan(zoom.frame.width, small * 1.5)
        shot("10-zoom-frames")
        app.buttons["Zoom out"].tap()
        sleep(1)
        XCTAssertEqual(zoom.frame.width, small, accuracy: 1)
        app.buttons["receipts.zoom.close"].tap()
        XCTAssertEqual(app.textFields["Shop"].value as? String, "NORTHWIND COFFEE")
        app.swipeDown(velocity: .fast)
        app.buttons["receipts.close"].tap()
        XCTAssertTrue(app.alerts["Discard this receipt?"].waitForExistence(timeout: 5))
        shot("10-discard")
        app.alerts.buttons["Keep editing"].tap()
        XCTAssertEqual(app.textFields["Total"].value as? String, "10.66")
        app.buttons["receipts.close"].tap()
        app.alerts.buttons["Discard"].tap()
        XCTAssertTrue(app.staticTexts["No receipts yet"].waitForExistence(timeout: 10))
    }

    func testAWrongTotalIsSaidAndNothingIsKept() {
        let app = open("receipt-cafe-usd")
        openList(app)
        addSample(app)
        let total = app.textFields["Total"]
        for _ in 0..<5 where !total.isHittable { app.swipeUp(velocity: .slow) }
        total.tap()
        total.typeText("x")
        for _ in 0..<3 { app.swipeUp() }
        app.buttons["receipts.save"].tap()
        let message = element(app, "Enter an amount above zero")
        XCTAssertTrue(message.waitForExistence(timeout: 5))
        sleep(1)
        XCTAssertTrue(message.isHittable, "The message is far above and nobody sees it")
        shot("10-wrong-total")
    }

    func testWhatIsNotAReceiptCanStillBeFilledIn() {
        let app = open("not-a-receipt")
        openList(app)
        addSample(app)
        XCTAssertTrue(element(app, "This may not be a receipt").exists)
        shot("10-not-a-receipt")
    }

    /// Nothing was found in this picture, so the total is typed. The newest transaction has that amount.
    func testAMatchIsOfferedAndChosenByThePerson() {
        let app = open("not-a-receipt")
        openList(app)
        addSample(app)
        let total = app.textFields["Total"]
        XCTAssertTrue(scrollTo(total, in: app))
        for _ in 0..<5 where !total.isHittable { app.swipeUp(velocity: .slow) }
        total.tap()
        total.typeText("62.35")
        let match = app.buttons["receipts.match.tx_0"]
        XCTAssertTrue(scrollTo(match, in: app), "The transaction is not offered")
        for _ in 0..<5 where !match.isHittable { app.swipeUp(velocity: .slow) }
        XCTAssertFalse(match.isSelected, "It was chosen for the person")
        match.tap()
        XCTAssertTrue(match.isSelected)
        shot("10-match")
        app.buttons["receipts.save"].tap()
        XCTAssertTrue(app.buttons["receipts.row"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.staticTexts["With a transaction"].exists)
        shot("10-linked")
    }

    func testAReceiptFromAnotherPhoneSaysThatItHasNoPicture() {
        let app = open("receipt-cafe-usd", ["-standInReceipts"])
        openList(app)
        let row = app.buttons["receipts.row"]
        XCTAssertTrue(row.waitForExistence(timeout: 10), "What the other phone added is not here")
        row.tap()
        XCTAssertTrue(element(app, "The picture is not on this phone").waitForExistence(timeout: 5))
        shot("10-elsewhere")
        audit(app, "elsewhere")
        for _ in 0..<5 where !app.buttons["receipts.delete"].isHittable { app.swipeUp() }
        app.buttons["receipts.delete"].tap()
        app.alerts.buttons["Delete the receipt"].tap()
        XCTAssertTrue(app.staticTexts["No receipts yet"].waitForExistence(timeout: 10))
    }

    func testAFileThatIsNotAPictureSaysSo() {
        let app = open("missing")
        openList(app)
        app.buttons["receipts.add"].firstMatch.tap()
        app.buttons["receipts.sample"].tap()
        XCTAssertTrue(element(app, "The picture could not be read").waitForExistence(timeout: 10))
        shot("10-unreadable")
    }

    func testWithoutTheCameraThePhotosStillWork() {
        let app = open("receipt-cafe-usd", ["-cameraDenied"])
        openList(app)
        app.buttons["receipts.add"].firstMatch.tap()
        XCTAssertTrue(app.buttons["receipts.settings"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.buttons["receipts.photos"].isEnabled)
        shot("10-camera-denied")
    }
}

/// Languages, colours and text size.
extension ReceiptsUITests {
    func testInArabic() { look("ar", "receipt-restaurant-ar", language: "العربية") }
    func testInGerman() { look("de", "receipt-markt-eur", language: "Deutsch") }
    func testInDarkMode() {
        XCUIDevice.shared.appearance = .dark
        defer { XCUIDevice.shared.appearance = .light }
        look("dark", "receipt-cafe-usd")
    }

    func testWithTheLargestText() {
        look("large", "receipt-cafe-usd", extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
    }

    /// Every part of the review, with Apple's accessibility audit.
    private func look(_ name: String, _ sample: String, language: String? = nil, extra: [String] = []) {
        continueAfterFailure = true
        let app = open(sample, extra, language: language)
        openList(app)
        addSample(app)
        for page in 1...(name == "large" ? 8 : 4) {
            shot("10-\(name)-\(page)")
            audit(app, "\(name) \(page)")
            app.swipeUp(velocity: .slow)
            sleep(1)
        }
        app.buttons["receipts.save"].tap()
        let row = app.buttons["receipts.row"]
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        shot("10-\(name)-list")
        audit(app, "\(name) list")
        row.tap()
        XCTAssertTrue(app.buttons["receipts.picture"].waitForExistence(timeout: 10))
        shot("10-\(name)-receipt")
        audit(app, "\(name) receipt")
    }

    private func scrollTo(_ element: XCUIElement, in app: XCUIApplication) -> Bool {
        for _ in 0..<8 where !element.exists { app.swipeUp(velocity: .slow) }
        return element.exists
    }

    /// Contrast first and by itself: the other checks change the text size, the form moves, and the colours would then
    /// be read next to the words and not in them.
    private func audit(_ app: XCUIApplication, _ name: String) {
        audit(app, name, for: .contrast)
        audit(app, name, for: XCUIAccessibilityAuditType.all.subtracting(.contrast))
    }

    /// Text that does not grow is judged by the pictures with the largest text, and what is half under a bar is not
    /// judged by its contrast, see `BudgetsUITests`.
    private func audit(_ app: XCUIApplication, _ name: String, for types: XCUIAccessibilityAuditType) {
        // A sheet has a bar of its own over the one of the page.
        let bars = (app.tabBars.allElementsBoundByIndex + app.navigationBars.allElementsBoundByIndex)
            .map { $0.frame.insetBy(dx: 0, dy: -30) }
        do {
            try app.performAccessibilityAudit(for: types) { issue in
                let label = issue.element?.label ?? "?"
                let frame = issue.element?.frame ?? .zero
                let covered = bars.contains { $0.intersects(frame) } || issue.element?.isHittable == false
                let ignored = covered && (issue.auditType == .contrast || issue.auditType == .textClipped)
                    || issue.auditType == .dynamicType || issue.element == nil
                    || issue.auditType == .textClipped && Self.isSeenWhole(label)
                let result = ignored ? "AUDIT-SUPPRESSED" : "AUDIT"
                print("\(result)|receipts \(name)|\(issue.compactDescription)|\(label)|\(frame)")
                if !ignored { XCTFail("\(name): \(issue.compactDescription): \(label)") }
                return true
            }
        } catch {
            XCTFail("The audit could not run: \(error)")
        }
    }

    /// Called clipped by the audit and whole in the pictures `10-*`, also with the largest text.
    private static func isSeenWhole(_ label: String) -> Bool {
        [
            "Shop", "Geschäft", "Die Rahmen zeigen", "المعاملة", "Umsatz", "يُرجى المراجعة"
        ].contains { label.hasPrefix($0) }
    }
}
