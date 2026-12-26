import Foundation
import Testing
@testable import Transactions

/// The same transaction changed in two places, and edits the server does not take.
struct AnnotationConflictTests {
    let bank = FakeBank()
    let folder = URL.temporaryDirectory.appending(path: "conflicts-\(UUID().uuidString)")

    private func launch() async throws -> Phone { try await .launch(bank, folder) }

    @Test(arguments: [(AnnotationChoice.mine, "Mine"), (.theirs, "Theirs")])
    func twoDifferentNotesWaitForThePerson(choice: AnnotationChoice, expected: String) async throws {
        let phone = try await launch()
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { $0.note = "Mine" }
        bank.notes.change("a-100") { $0.note = "Theirs" }
        bank.fail(nil)
        await phone.sync.sync()

        #expect(await phone.row("a-100")?.syncState == .needsAttention)
        #expect(bank.notes.entry("a-100")?.note == "Theirs")
        let problem = try #require(try await phone.notes.problem(for: "a-100"))
        #expect(problem.kind == .conflict(mine: Annotation(note: "Mine"), theirs: Annotation(note: "Theirs")))

        #expect(try await phone.notes.resolve(problem, for: "a-100", keeping: choice))
        await phone.sync.sync()
        #expect(bank.notes.entry("a-100")?.note == expected)
        #expect(await phone.row("a-100")?.annotation.note == expected)
        #expect(await phone.row("a-100")?.syncState == .synced)
        #expect(try await phone.notes.problem(for: "a-100") == nil)
    }

    @Test(arguments: [400, 404])
    func aRefusedEditStaysOnThePhoneUntilThePersonDropsIt(status: Int) async throws {
        let phone = try await launch()
        bank.notes.refuse(with: status)
        try await phone.write("a-100") { $0.note = "Mine" }
        await phone.sync.sync()
        #expect(await phone.row("a-100")?.annotation.note == "Mine")
        let problem = try #require(try await phone.notes.problem(for: "a-100"))
        #expect(problem.kind == .refused)
        #expect(try await phone.notes.resolve(problem, for: "a-100", keeping: .theirs))
        #expect(await phone.row("a-100")?.annotation == Annotation())
        #expect(await phone.row("a-100")?.syncState == .synced)
    }

    /// The person adds a tag in an editor that was opened before the note arrived.
    @Test func aNoteThatArrivesWhileTheEditorIsOpenIsNotRemoved() async throws {
        let phone = try await launch()
        let opened = try await phone.notes.current(for: "a-100")
        bank.notes.change("a-100") { $0.note = "Theirs"; $0.category = "Rent" }
        await phone.sync.sync()
        try await EditAnnotationUseCase(repository: phone.notes)
            .execute(Annotation(tags: ["mine"]), from: opened, for: "a-100")
        await phone.sync.sync()
        let server = try #require(bank.notes.entry("a-100"))
        #expect((server.note, server.tags, server.category) == ("Theirs", ["mine"], "Rent"))
    }

    /// The person goes on writing while the conflict waits. The question is about all of it, and is asked once.
    @Test(arguments: [(AnnotationChoice.mine, "Mine, longer"), (.theirs, "Theirs")])
    func aConflictCoversLaterEditsToo(choice: AnnotationChoice, expected: String) async throws {
        let phone = try await launch()
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { $0.note = "Mine" }
        bank.notes.change("a-100") { $0.note = "Theirs" }
        bank.fail(nil)
        await phone.sync.sync()
        try await phone.write("a-100") { $0.note = "Mine, longer"; $0.tags = ["later"] }
        await phone.sync.sync()
        let problem = try #require(try await phone.notes.problem(for: "a-100"))
        let mine = Annotation(note: "Mine, longer", tags: ["later"])
        #expect(problem.kind == .conflict(mine: mine, theirs: Annotation(note: "Theirs")))
        #expect(try await phone.notes.resolve(problem, for: "a-100", keeping: choice))
        await phone.sync.sync()
        #expect(try await phone.notes.problem(for: "a-100") == nil)
        #expect(bank.notes.entry("a-100")?.note == expected)
        #expect(bank.notes.entry("a-100")?.tags == ["later"])
    }
}
