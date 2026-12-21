import Core
import Foundation
import Testing
@testable import Transactions

struct CachedTransactionsRepositoryTests {
    let bank = FakeBank()

    private func repository(at url: URL? = nil) -> CachedTransactionsRepository {
        CachedTransactionsRepository(client: bank.client, storeURL: url)
    }

    private func minutes(_ snapshot: FeedSnapshot) -> [Int] {
        snapshot.rows.map { Int($0.bookedAt.timeIntervalSince1970 / 60) }
    }

    @Test func pagesThroughTwoAccountsInOneOrderWithoutHoles() async throws {
        bank.set([100, 90, 80, 70, 60, 50, 40], for: "a")
        bank.set([95, 45, 35, 25, 15], for: "b")
        let repository = repository()
        var snapshot = try await repository.refresh(accountIDs: ["a", "b"])
        var seen = [minutes(snapshot)]
        while snapshot.hasMore {
            snapshot = try await repository.loadMore()
            seen.append(minutes(snapshot))
        }
        let all = [100, 95, 90, 80, 70, 60, 50, 45, 40, 35, 25, 15]
        #expect(minutes(snapshot) == all)
        // Every step is the top of the final list: nothing is ever inserted in the middle.
        #expect(seen.allSatisfy { Array(all.prefix($0.count)) == $0 })
    }

    @Test func refreshAddsNewRowsAndDropsVanishedOnes() async throws {
        bank.set([50, 40, 30, 20], for: "a")
        let repository = repository()
        _ = try await repository.refresh(accountIDs: ["a"])
        _ = try await repository.loadMore()
        bank.set([60, 50, 30, 20], for: "a")
        #expect(minutes(try await repository.refresh(accountIDs: ["a"])) == [60, 50, 30, 20])
    }

    @Test func aFailedCallKeepsTheSavedRows() async throws {
        bank.set([3, 2, 1], for: "a")
        let repository = repository()
        let saved = try await repository.refresh(accountIDs: ["a"])
        bank.fail(.cannotConnectToHost)
        await #expect(throws: AppError.offline) { try await repository.refresh(accountIDs: ["a"]) }
        #expect(await repository.cached() == saved)
    }

    @Test func savedRowsSurviveARestartAndCanBeErased() async throws {
        bank.set([3, 2, 1], for: "a")
        let url = URL.temporaryDirectory.appending(path: "transactions-\(UUID().uuidString).store")
        let saved = try await repository(at: url).refresh(accountIDs: ["a"])
        let reopened = repository(at: url)
        #expect(await reopened.cached() == saved)
        await reopened.erase()
        #expect(await reopened.cached().rows.isEmpty)
    }

    @Test func theWholeHistoryLoadsInLargePages() async throws {
        bank.set(Array(1...10), for: "a")
        let repository = repository()
        _ = try await repository.refresh(accountIDs: ["a"])
        var updates: [FeedSnapshot] = []
        let useCase = LoadHistoryUseCase(repository: repository, pagesPerUpdate: 2)
        for try await snapshot in useCase.execute() { updates.append(snapshot) }
        #expect(updates.last?.rows.count == 10)
        #expect(updates.last?.hasMore == false)
        #expect(updates.count == 2)
        #expect(bank.requests.last?.contains("limit=100") == true)
    }

    @Test func aSlowOlderPageCannotLeaveAHoleAfterARefresh() async throws {
        bank.set([10, 9, 8, 7, 6, 5], for: "a")
        let repository = repository()
        _ = try await repository.refresh(accountIDs: ["a"])
        bank.holdNextOlderPage()
        let older = Task { try await repository.loadMore() }
        while !bank.isHolding { await Task.yield() }
        // More than a page of new rows arrived, so the refresh starts the list again.
        let newer = [20, 19, 18, 17, 16, 15, 14]
        bank.set(newer + [10, 9, 8, 7, 6, 5], for: "a")
        _ = try await repository.refresh(accountIDs: ["a"])
        bank.release()
        _ = try await older.value
        var snapshot = await repository.cached()
        while snapshot.hasMore { snapshot = try await repository.loadMore() }
        #expect(minutes(snapshot) == newer + [10, 9, 8, 7, 6, 5])
    }

    @Test func rowsFoundBySearchDoNotHideAGap() async throws {
        bank.set([3, 2, 1], for: "a")
        let repository = repository()
        _ = try await repository.refresh(accountIDs: ["a"])
        bank.set([20, 19, 18, 17, 16, 15, 3, 2, 1], for: "a")
        _ = try await repository.search("Row", accountIDs: ["a"])
        var snapshot = try await repository.refresh(accountIDs: ["a"])
        while snapshot.hasMore { snapshot = try await repository.loadMore() }
        #expect(minutes(snapshot) == [20, 19, 18, 17, 16, 15, 3, 2, 1])
    }

    @Test func aSearchWithMoreOnTheServerIsCutWhereItWouldHaveHoles() async throws {
        bank.set([100, 90, 80, 70], for: "a")
        bank.set([85, 10], for: "b")
        let found = try await repository().search("Row", accountIDs: ["a", "b"])
        #expect(found.truncated)
        #expect(found.rows.map(\.id) == ["a-100", "a-90", "b-85", "a-80"])
    }

    @Test func aClosedAccountIsForgotten() async throws {
        bank.set([9, 8, 7, 6], for: "a")
        bank.set([5], for: "b")
        let repository = repository()
        _ = try await repository.refresh(accountIDs: ["a", "b"])
        let after = try await repository.refresh(accountIDs: ["b"])
        #expect(minutes(after) == [5])
        #expect(!after.hasMore)
    }

    @Test func searchSendsTheTextEncodedToEveryAccount() async throws {
        bank.set([1], for: "a")
        bank.set([2], for: "b")
        let found = try await repository().search("a&b c", accountIDs: ["a", "b"])
        #expect(found.rows.map(\.id) == ["b-2", "a-1"])
        #expect(!found.truncated)
        #expect(bank.requests.count == 2)
        #expect(bank.requests.allSatisfy { $0.contains("q=a%26b%20c") })
    }
}
