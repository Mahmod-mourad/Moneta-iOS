import Foundation
import Testing
@testable import Transactions

/// Nothing that someone wrote elsewhere may be replaced before this person has seen it.
struct UnseenChangeTests {
    let bank = FakeBank()
    let folder = URL.temporaryDirectory.appending(path: "unseen-\(UUID().uuidString)")

    /// The question shows "Theirs 1". Before the answer, a sync brings in "Theirs 2".
    @Test func keepingMineAsksAgainWhenTheOtherVersionChanged() async throws {
        let phone = try await Phone.launch(bank, folder)
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { $0.note = "Mine" }
        bank.notes.change("a-100") { $0.note = "Theirs 1" }
        bank.fail(nil)
        await phone.sync.sync()
        let shown = try #require(try await phone.notes.problem(for: "a-100"))
        bank.notes.change("a-100") { $0.note = "Theirs 2" }
        await phone.sync.sync()
        for choice in [AnnotationChoice.mine, .theirs] {
            #expect(try await phone.notes.resolve(shown, for: "a-100", keeping: choice) == false)
        }
        await phone.sync.sync()
        #expect(bank.notes.entry("a-100")?.note == "Theirs 2")
        let next = try #require(try await phone.notes.problem(for: "a-100"))
        guard case let .conflict(mine, theirs) = next.kind else { Issue.record("No question"); return }
        #expect((mine.note, theirs.note) == ("Mine", "Theirs 2"))
        #expect(try await phone.notes.resolve(next, for: "a-100", keeping: .mine))
        await phone.sync.sync()
        #expect(bank.notes.entry("a-100")?.note == "Mine")
    }

    /// The question about a refused edit does not show another version, so its answer cannot mean "replace it".
    @Test func tryingARefusedEditAgainAsksWhenTheNoteWasChangedElsewhere() async throws {
        let phone = try await Phone.launch(bank, folder)
        bank.notes.refuse(with: 400)
        try await phone.write("a-100") { $0.note = "Mine" }
        await phone.sync.sync()
        bank.notes.refuse(with: nil)
        bank.notes.change("a-100") { $0.note = "Theirs" }
        await phone.sync.sync()
        let refused = try #require(try await phone.notes.problem(for: "a-100"))
        #expect(refused.kind == .refused)
        #expect(try await phone.notes.resolve(refused, for: "a-100", keeping: .mine))
        await phone.sync.sync()
        #expect(bank.notes.entry("a-100")?.note == "Theirs")
        guard case .conflict = try await phone.notes.problem(for: "a-100")?.kind else {
            Issue.record("Nobody was asked")
            return
        }
    }

    /// Saved, the answer lost, then refused. The person tries again, and the server still knows the edit.
    @Test func tryingAgainAfterALostAnswerDoesNotUndoALaterChange() async throws {
        let phone = try await Phone.launch(bank, folder)
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { $0.note = "Mine" }
        await phone.sync.sync()
        bank.fail(nil)
        bank.notes.loseNextAnswer()
        await phone.sync.sync()
        bank.notes.change("a-100") { $0.note = "" }
        bank.notes.refuse(with: 404)
        await phone.sync.sync()
        let refused = try #require(try await phone.notes.problem(for: "a-100"))
        bank.notes.refuse(with: nil)
        #expect(try await phone.notes.resolve(refused, for: "a-100", keeping: .mine))
        await phone.sync.sync()
        #expect(bank.notes.edits == 1)
        #expect(bank.notes.entry("a-100")?.note == "")
    }

    /// The server saved the edit and the answer was lost. Then someone else undid it. Trying again must not redo it.
    @Test(arguments: ["note", "tag", "category"])
    func aLostAnswerDoesNotUndoALaterChange(field: String) async throws {
        let phone = try await Phone.launch(bank, folder)
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { annotation in
            switch field {
            case "note": annotation.note = "Mine"
            case "tag": annotation.tags = ["mine"]
            default: annotation.category = "Rent"
            }
        }
        await phone.sync.sync()
        bank.fail(nil)
        bank.notes.loseNextAnswer()
        await phone.sync.sync()
        #expect(await phone.row("a-100")?.syncState == .pending)
        bank.notes.change("a-100") { ($0.note, $0.tags, $0.category) = ("", [], field == "category" ? "Dining" : nil) }
        await phone.sync.sync()
        #expect(bank.notes.edits == 1)
        #expect(bank.notes.entry("a-100")?.version == 2)
        #expect(await phone.row("a-100")?.syncState == .synced)
        #expect(await phone.row("a-100")?.annotation.note == "")
    }
}
