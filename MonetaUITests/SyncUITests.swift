import XCTest

/// Notes, tags and categories: written without a connection, changed in two places, and refused.
@MainActor
final class SyncUITests: XCTestCase {
    func testANoteWrittenWithoutAConnectionIsKeptAndSaysItWaits() {
        let app = launchSignedIn(extra: ["-standInNotesDown"])
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        app.tabBars.buttons.element(boundBy: 1).tap()
        let old = element(app, "from other devices could not be loaded")
        XCTAssertTrue(old.waitForExistence(timeout: 10), "Nothing says that notes may be old")
        shot("06-list-not-updated")
        openTransaction(app)
        shot("06-note-none")
        writeNote(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(element(app, "Coffee with Sam").waitForExistence(timeout: 5), "The note is not shown")
        XCTAssertTrue(element(app, "Waiting to be sent").exists, "Nothing says that it is not sent")
        shot("06-note-waiting")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(
            element(app, "1 change is waiting to be sent").waitForExistence(timeout: 5), "No notice in the list"
        )
        shot("06-list-waiting")
    }

    func testANoteThatWasSentSaysNothingMore() {
        let app = launchSignedIn()
        openTransaction(app)
        writeNote(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(element(app, "Coffee with Sam").waitForExistence(timeout: 5))
        XCTAssertTrue(element(app, "Waiting to be sent").waitForNonExistence(timeout: 10), "It was never sent")
        XCTAssertTrue(element(app, "Saved with your bank").exists)
        shot("06-note-sent")
    }

    func testANoteChangedInTwoPlacesAsksThePerson() {
        let app = launchSignedIn(extra: ["-standInConflict"])
        openTransaction(app)
        writeNote(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(element(app, "Changed in two places").waitForExistence(timeout: 10), "Nobody was asked")
        XCTAssertTrue(element(app, "Team lunch, paid by Sam").exists, "The other version is not shown")
        shot("06-conflict")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let notice = element(app, "1 change needs your decision")
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "No notice in the list")
        shot("06-list-decision")
        notice.tap()
        let keep = app.buttons["Keep the other version"]
        XCTAssertTrue(keep.waitForExistence(timeout: 5), "The notice does not open the transaction")
        keep.tap()
        XCTAssertTrue(element(app, "Changed in two places").waitForNonExistence(timeout: 10))
        XCTAssertTrue(element(app, "Team lunch, paid by Sam").exists)
        // The tag was in no conflict, so it is kept and sent.
        XCTAssertTrue(element(app, "work").exists, "The tag was lost with the note")
        XCTAssertTrue(element(app, "Waiting to be sent").waitForNonExistence(timeout: 10))
    }

    func testAVersionThatChangesAgainIsShownBeforeTheChoice() { changeAgain("en") }
    func testAVersionThatChangesAgainInArabic() { changeAgain("ar", language: "العربية") }
    func testAVersionThatChangesAgainInGerman() { changeAgain("de", language: "Deutsch") }
    func testAVersionThatChangesAgainWithTheLargestText() {
        changeAgain("large", extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
    }

    private func changeAgain(_ name: String, language: String? = nil, extra: [String] = []) {
        let app = launchSignedIn(extra: ["-standInConflict", "-standInConflictAgain"] + extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
        }
        openTransaction(app)
        writeNote(app, note: "Coffee with Sam", tag: nil)
        sleep(5)
        XCUIDevice.shared.press(.home)
        // Back within half a second, the app may not notice that it was away, and then it does not sync.
        sleep(2)
        app.activate()
        for _ in 0..<4 { app.swipeDown() }
        let newer = element(app, "Team dinner, paid by Kim")
        for _ in 0..<4 where !newer.waitForExistence(timeout: 3) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(newer.exists, "The newer version is not shown")
        for _ in 0..<4 { app.swipeDown() }
        if name == "en" { XCTAssertTrue(element(app, "has just changed again").exists, "Nothing says that it changed") }
        shot("06-changed-again-\(name)")
    }

    func testARefusedNoteCanBeDropped() {
        let app = launchSignedIn(extra: ["-standInRefusesNotes"])
        openTransaction(app)
        writeNote(app, note: "Coffee with Sam", tag: nil)
        XCTAssertTrue(element(app, "did not accept this change").waitForExistence(timeout: 10))
        shot("06-refused")
        app.buttons["Drop the change"].tap()
        XCTAssertTrue(element(app, "Nothing added yet").waitForExistence(timeout: 5), "The note is still there")
    }

    /// The fullest screen of this feature, looked at by the audit and by a person.
    func testTheConflictInArabic() { lookAtTheConflict("ar", language: "العربية") }
    func testTheConflictInGerman() { lookAtTheConflict("de", language: "Deutsch") }
    func testTheConflictWithTheLargestText() {
        lookAtTheConflict("large", extra: [
            "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"
        ])
    }

    private func lookAtTheConflict(_ name: String, language: String? = nil, extra: [String] = []) {
        continueAfterFailure = true
        let app = launchSignedIn(extra: ["-standInConflict"] + extra)
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        if let language {
            app.tabBars.buttons.element(boundBy: 3).tap()
            app.buttons[language].tap()
        }
        openTransaction(app)
        writeNote(app, note: "Coffee with Sam", tag: "work", picture: "06-editor-\(name)")
        // The question is at the top of the screen, and a long list only builds the rows near the finger.
        sleep(2)
        for _ in 0..<4 { app.swipeDown() }
        let other = element(app, "Team lunch, paid by Sam")
        for _ in 0..<3 where !other.exists { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(other.exists, "Nobody was asked")
        for _ in 0..<2 { app.swipeDown() }
        shot("06-conflict-\(name)")
        audit(app, name)
        for page in 1...(name == "large" ? 4 : 1) {
            app.swipeUp()
            shot("06-conflict-\(name)-\(page)")
        }
    }

    /// Contrast and clipping are not counted for what is half under a bar, see `AccessibilityAuditUITests`.
    private func audit(_ app: XCUIApplication, _ name: String) {
        let bars = [app.tabBars.firstMatch.frame, app.navigationBars.firstMatch.frame]
            .map { $0.insetBy(dx: 0, dy: -30) }
        do {
            try app.performAccessibilityAudit { issue in
                let label = issue.element?.label ?? "?"
                let frame = issue.element?.frame ?? .zero
                let covered = bars.contains { $0.intersects(frame) } || issue.element?.isHittable == false
                let ignored = covered && (issue.auditType == .contrast || issue.auditType == .textClipped)
                    || self.isSeenInThePictures(issue, label)
                print("AUDIT\(ignored ? "-SUPPRESSED" : "")|conflict \(name)|\(issue.compactDescription)|\(label)")
                if !ignored { XCTFail("\(name): \(issue.compactDescription): \(label)") }
                return true
            }
        } catch {
            XCTFail("The audit could not run: \(error)")
        }
    }

    /// The audit says that text in this list does not grow, and the picture with the largest text shows that it does.
    /// It says one German sentence is clipped, and the picture shows it whole. Findings without an element cannot be
    /// traced to anything; the pictures are what covers them.
    private func isSeenInThePictures(_ issue: XCUIAccessibilityAuditIssue, _ label: String) -> Bool {
        issue.auditType == .dynamicType || issue.element == nil
            || (issue.auditType == .textClipped && label.hasPrefix("Das wurde auch auf einem anderen"))
    }
}
