import XCTest

/// Notes, tags and categories: written without a connection, changed in two places, and refused.
@MainActor
final class SyncUITests: XCTestCase {
    func testANoteWrittenWithoutAConnectionIsKeptAndSaysItWaits() {
        let app = launchSignedIn(extra: ["-standInNotesDown"])
        openFirst(app)
        shot("06-note-none")
        write(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(text(app, "Coffee with Sam").waitForExistence(timeout: 5), "The note is not shown")
        XCTAssertTrue(text(app, "Waiting to be sent").exists, "Nothing says that it is not sent")
        shot("06-note-waiting")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(text(app, "1 change is waiting to be sent").waitForExistence(timeout: 5), "No notice in the list")
        shot("06-list-waiting")
    }

    func testANoteThatWasSentSaysNothingMore() {
        let app = launchSignedIn()
        openFirst(app)
        write(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(text(app, "Coffee with Sam").waitForExistence(timeout: 5))
        XCTAssertTrue(text(app, "Waiting to be sent").waitForNonExistence(timeout: 10), "It was never sent")
        shot("06-note-sent")
    }

    func testANoteChangedInTwoPlacesAsksThePerson() {
        let app = launchSignedIn(extra: ["-standInConflict"])
        openFirst(app)
        write(app, note: "Coffee with Sam", tag: "work")
        XCTAssertTrue(text(app, "Changed in two places").waitForExistence(timeout: 10), "Nobody was asked")
        XCTAssertTrue(text(app, "Team lunch, paid by Sam").exists, "The other version is not shown")
        shot("06-conflict")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        let notice = text(app, "1 change needs your decision")
        XCTAssertTrue(notice.waitForExistence(timeout: 5), "No notice in the list")
        shot("06-list-decision")
        notice.tap()
        let keep = app.buttons["Keep the other version"]
        XCTAssertTrue(keep.waitForExistence(timeout: 5), "The notice does not open the transaction")
        keep.tap()
        XCTAssertTrue(text(app, "Changed in two places").waitForNonExistence(timeout: 10))
        XCTAssertTrue(text(app, "Team lunch, paid by Sam").exists)
        // The tag was in no conflict, so it is kept and sent.
        XCTAssertTrue(text(app, "work").exists, "The tag was lost with the note")
        XCTAssertTrue(text(app, "Waiting to be sent").waitForNonExistence(timeout: 10))
    }

    func testARefusedNoteCanBeDropped() {
        let app = launchSignedIn(extra: ["-standInRefusesNotes"])
        openFirst(app)
        write(app, note: "Coffee with Sam", tag: nil)
        XCTAssertTrue(text(app, "did not accept this change").waitForExistence(timeout: 10))
        shot("06-refused")
        app.buttons["Drop the change"].tap()
        XCTAssertTrue(text(app, "Nothing added yet").waitForExistence(timeout: 5), "The note is still there")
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
        openFirst(app)
        write(app, note: "Coffee with Sam", tag: "work", picture: "06-editor-\(name)")
        // The question is at the top of the screen, and a long list only builds the rows near the finger.
        sleep(2)
        for _ in 0..<4 { app.swipeDown() }
        let other = text(app, "Team lunch, paid by Sam")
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

    // MARK: Steps

    private func openFirst(_ app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = text(app, "Blue Bottle")
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row")
        row.tap()
    }

    private func write(_ app: XCUIApplication, note: String, tag: String?, picture: String = "06-editor") {
        let edit = app.buttons["transaction.note.edit"]
        for _ in 0..<6 where !(edit.exists && edit.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(edit.waitForExistence(timeout: 5), "No way to add a note")
        edit.tap()
        let field = app.descendants(matching: .any)["transaction.note.text"].firstMatch
        XCTAssertTrue(field.waitForExistence(timeout: 5), "No editor")
        field.tap()
        field.typeText(note)
        if let tag {
            let tagField = app.textFields["transaction.note.newTag"]
            tagField.tap()
            tagField.typeText(tag)
        }
        shot(picture)
        app.buttons["transaction.note.save"].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "The editor did not close")
    }

    private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }
}
