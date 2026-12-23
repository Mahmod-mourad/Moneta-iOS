import Core
import Foundation
import Testing
@testable import Transactions

struct CategoryOverrideTests {
    let bank = FakeBank()
    let folder = URL.temporaryDirectory.appending(path: "overrides-\(UUID().uuidString)")

    private func repository() -> CachedTransactionsRepository {
        CachedTransactionsRepository(client: bank.client, storeURL: folder.appending(path: "t.store"))
    }

    private func categories(_ snapshot: FeedSnapshot) -> [String] {
        snapshot.rows.map(\.category)
    }

    @Test func anAcceptedCategorySurvivesARefreshAndARelaunch() async throws {
        bank.set([100, 90], for: "a")
        let first = repository()
        _ = try await first.refresh(accountIDs: ["a"])
        try await first.setCategory("Groceries", for: "a-90")

        #expect(categories(try await first.refresh(accountIDs: ["a"])) == ["Dining", "Groceries"])
        #expect(categories(await repository().cached()) == ["Dining", "Groceries"])
    }

    @Test func searchResultsShowTheAcceptedCategory() async throws {
        bank.set([100], for: "a")
        let repository = repository()
        try await repository.setCategory("Groceries", for: "a-100")

        let found = try await repository.search("row", accountIDs: ["a"])
        #expect(found.rows.map(\.category) == ["Groceries"])
    }

    @Test func eraseForgetsAcceptedCategories() async throws {
        bank.set([100], for: "a")
        let repository = repository()
        try await repository.setCategory("Groceries", for: "a-100")
        await repository.erase()

        #expect(categories(try await repository.refresh(accountIDs: ["a"])) == ["Dining"])
    }

    @Test func aDamagedFileIsIgnoredAndCanBeWrittenAgain() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("not json".utf8).write(to: folder.appending(path: "category-overrides.json"))
        bank.set([100], for: "a")
        let repository = repository()

        #expect(categories(try await repository.refresh(accountIDs: ["a"])) == ["Dining"])
        try await repository.setCategory("Groceries", for: "a-100")
        #expect(categories(await repository.cached()) == ["Groceries"])
    }

    /// Reading can fail for a while, for example on a locked phone. Writing then would lose the choices.
    @Test func aFileThatCannotBeReadNowIsNotOverwritten() async throws {
        let file = folder.appending(path: "overrides.json")
        let aside = folder.appending(path: "aside.json")
        try await CategoryOverrideStore(url: file).set("Rent", for: "old")
        try FileManager.default.moveItem(at: file, to: aside)
        // A folder in its place exists but cannot be read as a file.
        try FileManager.default.createDirectory(at: file, withIntermediateDirectories: true)

        let store = CategoryOverrideStore(url: file)
        #expect(await store.all().isEmpty)
        await #expect(throws: (any Error).self) { try await store.set("Dining", for: "new") }

        try FileManager.default.removeItem(at: file)
        try FileManager.default.moveItem(at: aside, to: file)
        try await store.set("Dining", for: "new")
        #expect(await CategoryOverrideStore(url: file).all() == ["old": "Rent", "new": "Dining"])
    }

    @Test(arguments: ["", "   ", String(repeating: "x", count: 41)])
    func aCategoryThatIsBlankOrTooLongIsRefused(name: String) async {
        let useCase = SetCategoryUseCase(repository: repository())
        await #expect(throws: AppError.self) { try await useCase.execute(name, for: "a-100") }
    }
}
