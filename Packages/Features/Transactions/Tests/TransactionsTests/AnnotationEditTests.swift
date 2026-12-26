import Testing
@testable import Transactions

struct AnnotationEditTests {
    private let seen = Annotation(note: "Lunch", tags: ["work"], category: nil)

    private func edit(_ change: (inout Annotation) -> Void) -> AnnotationEdit {
        var new = seen
        change(&new)
        return AnnotationEdit(from: seen, to: new)
    }

    @Test func aChangeNobodyElseTouchedIsSent() {
        let edit = edit { $0.note = "Lunch with Sam"; $0.tags = ["team"]; $0.category = "Dining" }
        let expected = Annotation(note: "Lunch with Sam", tags: ["team"], category: "Dining")
        #expect(edit.merged(into: seen) == .send(expected))
    }

    @Test func anEditThatTheServerAlreadyHasIsNotSentAgain() {
        let edit = edit { $0.note = "Lunch with Sam"; $0.tags = ["work", "team"] }
        #expect(edit.merged(into: edit.applied(to: seen)) == .alreadyThere)
    }

    @Test func tagsFromBothSidesAreJoined() {
        let edit = edit { $0.tags = ["mine"] }
        let server = Annotation(note: "Lunch", tags: ["work", "theirs"])
        #expect(edit.merged(into: server) == .send(Annotation(note: "Lunch", tags: ["theirs", "mine"])))
    }

    /// "work" and "Work" are one tag, and the person chose how it is written.
    @Test func anotherSpellingOfATagIsAChange() {
        let edit = edit { $0.tags = ["Work"] }
        let server = Annotation(note: "Lunch", tags: ["work", "theirs"])
        #expect(edit.merged(into: server) == .send(Annotation(note: "Lunch", tags: ["Work", "theirs"])))
        let again = AnnotationEdit(from: Annotation(tags: ["Work"]), to: Annotation(tags: ["WORK"]))
        #expect(AnnotationEdit(joining: [edit, again]).applied(to: server).tags == ["WORK", "theirs"])
    }

    @Test func theLastCategoryWins() {
        let edit = edit { $0.category = "Dining" }
        let server = Annotation(note: "Changed", tags: ["work"], category: "Rent")
        #expect(edit.merged(into: server) == .send(Annotation(note: "Changed", tags: ["work"], category: "Dining")))
    }

    @Test func goingBackToTheBanksCategoryIsAChangeToo() {
        let old = Annotation(category: "Rent")
        #expect(AnnotationEdit(from: old, to: Annotation()).merged(into: old) == .send(Annotation()))
    }

    /// Either text would be gone for good, so nobody but the person may choose.
    @Test func aNoteRewrittenOnBothSidesNeedsADecision() {
        let edit = edit { $0.note = "Mine"; $0.category = "Dining" }
        let server = Annotation(note: "Theirs", tags: ["work", "new"])
        #expect(edit.merged(into: server) == .needsDecision)

        let mine = edit.keepingMine(over: server)
        #expect(mine.merged(into: server) == .send(
            Annotation(note: "Mine", tags: ["work", "new"], category: "Dining")
        ))
        // The category was no conflict and is kept.
        let theirs = edit.keepingTheirs(over: server)
        #expect(theirs.merged(into: server) == .send(
            Annotation(note: "Theirs", tags: ["work", "new"], category: "Dining")
        ))
    }

    @Test func tagsThatDoNotFitTogetherNeedADecision() {
        let edit = edit { $0.tags = ["work", "mine"] }
        let server = Annotation(note: "Lunch", tags: ["work"] + (1...9).map { "t\($0)" })
        #expect(edit.merged(into: server) == .needsDecision)
        #expect(edit.keepingTheirs(over: server).isEmpty)
        guard case let .send(result) = edit.keepingMine(over: server).merged(into: server) else {
            Issue.record("Choosing did not settle it")
            return
        }
        #expect(result.tags.count == 10)
        #expect(result.tags.last == "mine")
    }

    /// A shortcut can be given any text.
    @Test func aNoteFromOutsideIsCleanedBeforeItIsShown() {
        let old = Annotation(note: "Old")
        #expect(old.adding(note: "Lunch\u{202E}\u{0007} at 1").note == "Old\nLunch at 1")
        #expect(old.adding(note: String(repeating: "a", count: 2000)).note.count == AnnotationRules.longestNote)
        #expect(old.adding(note: nil) == old)
    }

    @Test func rulesCleanWhatTheServerWouldRefuse() {
        let clean = AnnotationRules.clean(Annotation(
            note: "  a\u{202E}b\r\nc\u{0007} ", tags: [" Work ", "work", "", String(repeating: "x", count: 30), "a\nb"]
        ))
        #expect(clean.note == "ab\nc")
        #expect(clean.tags == ["Work", String(repeating: "x", count: 24), "ab"])
        #expect(AnnotationRules.clean(Annotation(tags: (0..<12).map(String.init))).tags.count == 10)
        // Counted like the server does, and never cut inside a character.
        let families = String(repeating: "👨‍👩‍👧‍👦", count: 100)
        let note = AnnotationRules.clean(Annotation(note: families)).note
        #expect(note.unicodeScalars.count <= 500)
        #expect(note.count == 71)
        #expect(note.allSatisfy { $0 == "👨‍👩‍👧‍👦" })
    }
}
