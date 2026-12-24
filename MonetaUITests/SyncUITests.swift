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

    // MARK: Steps

    private func openFirst(_ app: XCUIApplication) {
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15), "Not signed in")
        app.tabBars.buttons.element(boundBy: 1).tap()
        let row = text(app, "Blue Bottle")
        XCTAssertTrue(row.waitForExistence(timeout: 15), "No row")
        row.tap()
    }

    private func write(_ app: XCUIApplication, note: String, tag: String?) {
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
        shot("06-editor")
        app.buttons["Save"].firstMatch.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5), "The editor did not close")
    }

    private func text(_ app: XCUIApplication, _ part: String) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", part)).firstMatch
    }
}
