import Core
import Foundation
import Testing
@testable import Accounts

private struct StubRepository: AccountsRepository {
    var saved: AccountsSnapshot?
    var fresh: Result<AccountsSnapshot, AppError>

    func cached() async -> AccountsSnapshot? { saved }
    func refresh() async throws -> AccountsSnapshot { try fresh.get() }
}

struct LoadAccountsUseCaseTests {
    let old = AccountsSnapshot(accounts: [account("a", "1.00")], updatedAt: Date(timeIntervalSince1970: 1))
    let new = AccountsSnapshot(accounts: [account("a", "2.00")], updatedAt: Date(timeIntervalSince1970: 2))

    private func collect(_ repository: StubRepository) async -> (totals: [Money?], error: AppError?) {
        var totals: [Money?] = []
        do {
            for try await overview in LoadAccountsUseCase(repository: repository).execute() {
                totals.append(overview.total)
            }
            return (totals, nil)
        } catch {
            return (totals, error as? AppError)
        }
    }

    @Test func savedFirstThenFresh() async {
        let result = await collect(StubRepository(saved: old, fresh: .success(new)))
        #expect(result.totals == [amount("1"), amount("2")])
        #expect(result.error == nil)
    }

    @Test func nothingSavedGivesOnlyTheFreshOne() async {
        let result = await collect(StubRepository(fresh: .success(new)))
        #expect(result.totals == [amount("2")])
    }

    @Test func aFailedRefreshStillDeliversTheSavedOne() async {
        let result = await collect(StubRepository(saved: old, fresh: .failure(.offline)))
        #expect(result.totals == [amount("1")])
        #expect(result.error == .offline)
    }
}
