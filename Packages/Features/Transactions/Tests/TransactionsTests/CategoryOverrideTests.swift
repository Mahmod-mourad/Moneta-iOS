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

    private func accept(_ name: String, in repository: CachedTransactionsRepository, for id: String) async throws {
        try await SetCategoryUseCase(repository: repository.annotations).execute(name, for: id)
    }

    private func categories(_ snapshot: FeedSnapshot) -> [String] {
        snapshot.rows.map(\.category)
    }

    @Test func anAcceptedCategorySurvivesARefreshAndARelaunch() async throws {
        bank.set([100, 90], for: "a")
        let first = repository()
        _ = try await first.refresh(accountIDs: ["a"])
        try await accept("Groceries", in: first, for: "a-90")

        #expect(categories(try await first.refresh(accountIDs: ["a"])) == ["Dining", "Groceries"])
        #expect(categories(await repository().cached()) == ["Dining", "Groceries"])
    }

    @Test func searchResultsShowTheAcceptedCategory() async throws {
        bank.set([100], for: "a")
        let repository = repository()
        try await accept("Groceries", in: repository, for: "a-100")

        let found = try await repository.search("row", accountIDs: ["a"])
        #expect(found.rows.map(\.category) == ["Groceries"])
    }

    @Test func eraseForgetsAcceptedCategories() async throws {
        bank.set([100], for: "a")
        let repository = repository()
        try await accept("Groceries", in: repository, for: "a-100")
        await repository.annotations.sync.erase()
        await repository.erase()

        #expect(categories(try await repository.refresh(accountIDs: ["a"])) == ["Dining"])
    }

    @Test func aDamagedFileFromBeforeTheSyncIsIgnoredAndKept() async throws {
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let file = folder.appending(path: "category-overrides.json")
        try Data("not json".utf8).write(to: file)
        bank.set([100], for: "a")
        #expect(categories(try await repository().refresh(accountIDs: ["a"])) == ["Dining"])
        #expect(try Data(contentsOf: file) == Data("not json".utf8))
    }

    @Test(arguments: ["", "   ", String(repeating: "x", count: 41)])
    func aCategoryThatIsBlankOrTooLongIsRefused(name: String) async {
        let useCase = SetCategoryUseCase(repository: repository().annotations)
        await #expect(throws: AppError.self) { try await useCase.execute(name, for: "a-100") }
    }
}
