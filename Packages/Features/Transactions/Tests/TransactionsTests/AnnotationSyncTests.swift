import Core
import Foundation
import Sync
import SwiftData
import Testing
@testable import Transactions

/// One phone against the fake server, through the real store, queue and engine.
struct AnnotationSyncTests {
    let bank = FakeBank()
    let folder = URL.temporaryDirectory.appending(path: "notes-\(UUID().uuidString)")

    private func launch() async throws -> Phone { try await .launch(bank, folder) }

    @Test func anEditMadeOfflineIsThereAfterARelaunchAndIsSentWhenTheNetworkIsBack() async throws {
        _ = try await launch()
        bank.fail(.notConnectedToInternet)
        let offline = try await launch()
        try await offline.write("a-100") { $0.note = "Lunch"; $0.tags = ["work"]; $0.category = "Rent" }

        let relaunched = try await launch()
        let waiting = try #require(await relaunched.row("a-100"))
        #expect(waiting.annotation == Annotation(note: "Lunch", tags: ["work"], category: "Rent"))
        #expect(waiting.syncState == .pending)
        #expect(await relaunched.row("a-90")?.syncState == .synced)

        bank.fail(nil)
        await relaunched.sync.sync()
        #expect(await relaunched.row("a-100")?.syncState == .synced)
        #expect(await relaunched.row("a-100")?.annotation.note == "Lunch")
        let server = try #require(bank.notes.entry("a-100"))
        #expect((server.note, server.tags, server.category) == ("Lunch", ["work"], "Rent"))
    }

    @Test func aChangeFromAnotherPhoneArrives() async throws {
        let phone = try await launch()
        for id in ["a-100", "a-90", "elsewhere"] { bank.notes.change(id) { $0.note = "From \(id)" } }
        await phone.sync.sync()
        #expect(await phone.row("a-100")?.annotation.note == "From a-100")
        #expect(await phone.row("a-90")?.annotation.note == "From a-90")
    }

    /// The server saved it and the answer was lost. Sending it again must not make a second change.
    @Test func aLostAnswerDoesNotApplyTheEditTwice() async throws {
        let phone = try await launch()
        bank.notes.loseNextAnswer()
        try await phone.write("a-100") { $0.note = "Once" }
        await phone.sync.sync()
        await phone.sync.sync()
        #expect(bank.notes.edits == 1)
        #expect(bank.notes.entry("a-100")?.version == 1)
        #expect(await phone.row("a-100")?.syncState == .synced)
    }

    @Test func anEditOnTopOfAChangeFromElsewhereKeepsBoth() async throws {
        let phone = try await launch()
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-100") { $0.tags = ["mine"]; $0.category = "Rent" }
        bank.notes.change("a-100") { $0.tags = ["theirs"]; $0.note = "Theirs" }
        bank.fail(nil)
        await phone.sync.sync()
        let server = try #require(bank.notes.entry("a-100"))
        #expect((server.note, server.tags, server.category) == ("Theirs", ["theirs", "mine"], "Rent"))
        #expect(await phone.row("a-100")?.syncState == .synced)
    }

    /// The mock keeps notes in memory. After its restart the phone must not show ones that are gone.
    @Test func aServerThatStartedAgainIsReadFromTheBeginning() async throws {
        let phone = try await launch()
        try await phone.write("a-100") { $0.note = "Old" }
        await phone.sync.sync()
        bank.notes.restart()
        bank.notes.change("a-90") { $0.note = "New" }
        try await phone.write("a-100") { $0.tags = ["later"] }
        await phone.sync.sync()
        #expect(await phone.row("a-90")?.annotation.note == "New")
        #expect(await phone.row("a-100")?.annotation == Annotation(tags: ["later"]))
        #expect(bank.notes.entry("a-100")?.version == 1)
    }

    /// The connection drops while everything is read again: the saved notes must not disappear.
    @Test func notesStayWhenReadingEverythingAgainFails() async throws {
        let phone = try await launch()
        for id in ["a-100", "a-90", "x"] { bank.notes.change(id) { $0.note = "Old" } }
        await phone.sync.sync()
        bank.notes.restart()
        for id in ["a-100", "x", "y"] { bank.notes.change(id) { $0.note = "New" } }
        bank.notes.failAfterChangeRequests(2)
        await phone.sync.sync()
        #expect(await phone.row("a-100")?.annotation.note == "Old")
        #expect(await phone.row("a-90")?.annotation.note == "Old")
        bank.notes.failAfterChangeRequests(nil)
        await phone.sync.sync()
        #expect(await phone.row("a-100")?.annotation.note == "New")
        #expect(await phone.row("a-90")?.annotation == Annotation())
    }

    @Test func savingWhatIsAlreadyThereSendsNothing() async throws {
        let phone = try await launch()
        try await phone.write("a-100") { $0.note = "   " }
        await phone.sync.sync()
        #expect(bank.notes.edits == 0)
    }

    @Test func searchingSavedRowsFindsNotesAndTags() async throws {
        let phone = try await launch()
        try await phone.write("a-90") { $0.note = "Birthday"; $0.tags = ["family"] }
        let rows = await phone.transactions.cached().rows
        #expect(rows.filter { $0.matches("birth") }.map(\.id) == ["a-90"])
        #expect(rows.filter { $0.matches("FAMILY") }.map(\.id) == ["a-90"])
    }

    /// The server searches the bank's words, not what the person wrote.
    @Test func searchingOnlineFindsTheRowOnceByAWordInANote() async throws {
        let phone = try await launch()
        try await phone.write("a-90") { $0.note = "Birthday" }
        let search = SearchTransactionsUseCase(repository: phone.transactions) { [FeedAccount(id: "a", name: "A")] }
        #expect(try await search.execute("birthday").rows.filter { $0.id == "a-90" }.count == 1)
    }

    /// Version 1.0 kept accepted categories in a file. They must not be lost in the update.
    @Test func categoriesFromBeforeTheSyncBecomeEdits() async throws {
        let file = folder.appending(path: "category-overrides.json")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try JSONEncoder().encode(["a-90": "Health"]).write(to: file)
        let phone = try await launch()
        #expect(await phone.row("a-90")?.category == "Health")
        #expect(!FileManager.default.fileExists(atPath: file.path))
        await phone.sync.sync()
        #expect(bank.notes.entry("a-90")?.category == "Health")
    }

    @Test func aStoreFromVersionOneKeepsItsRows() async throws {
        let url = folder.appending(path: "t.store")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        do {
            let old = try ModelContainer(
                for: Schema(versionedSchema: TransactionsSchemaV1.self), configurations: ModelConfiguration(url: url)
            )
            let context = ModelContext(old)
            context.insert(TransactionRecord(row("kept", at: 5), amountMinor: -250))
            try context.save()
        }
        let store = try TransactionStoreFactory.make(url: url)
        #expect(try await store.rows().map(\.id) == ["kept"])
        try await store.save(["kept": ServerAnnotation(annotation: Annotation(note: "n"), version: 1)], cursor: "c")
        #expect(try await store.annotationCursor() == "c")
    }

    @Test func eraseRemovesNotesAndUnsentEdits() async throws {
        let phone = try await launch()
        try await phone.write("a-100") { $0.note = "Sent" }
        await phone.sync.sync()
        bank.fail(.notConnectedToInternet)
        try await phone.write("a-90") { $0.note = "Unsent" }
        await phone.sync.erase()
        await phone.transactions.erase()
        bank.notes.restart()
        bank.fail(nil)
        let next = try await launch()
        #expect(await next.row("a-100")?.annotation == Annotation())
        #expect(await next.row("a-90")?.annotation == Annotation())
    }
}
