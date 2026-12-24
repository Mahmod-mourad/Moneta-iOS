import Core
import Foundation
import Testing
@testable import Budgets

struct BudgetUseCaseTests {
    let budgets = FakeBudgets()
    let spending = FakeSpending()
    var load: LoadBudgetsUseCase {
        LoadBudgetsUseCase(
            repository: budgets, spending: spending.source, convert: convert,
            now: { moment("2026-12-15T12:00:00Z") }, calendar: { calendar() }
        )
    }

    @Test func savingChecksTheLimitAndKeepsTheRest() async throws {
        let save = SaveBudgetUseCase(repository: budgets)
        try await save.execute(category: "Dining", limitText: "1250,5", currency: .aed, warnAt: 70)
        #expect(try await budgets.all().map(\.budget) == [budget("Dining", "1250.50", .aed, warnAt: 70)])
        await #expect(throws: BudgetRules.LimitIssue.missing) {
            try await save.execute(category: "Dining", limitText: " ", currency: .eur, warnAt: 80)
        }
        await #expect(throws: BudgetRules.LimitIssue.invalid) {
            try await save.execute(category: "Dining", limitText: "0", currency: .eur, warnAt: 80)
        }
        await #expect(throws: AppError.self) {
            try await save.execute(category: "Income", limitText: "5", currency: .eur, warnAt: 80)
        }
        #expect(try await budgets.all().count == 1)
    }

    /// Another app may have set 83%. Changing only the limit has to work.
    @Test(arguments: [(50, true), (83, true), (95, true), (49, false), (96, false)])
    func everyPercentageOfTheServerCanBeSaved(warnAt: Int, isAllowed: Bool) async throws {
        let save = SaveBudgetUseCase(repository: budgets)
        try? await save.execute(category: "Dining", limitText: "5", currency: .eur, warnAt: warnAt)
        #expect(try await budgets.all().isEmpty != isAllowed)
    }

    @Test func withoutBudgetsNoTransactionsAreRead() async throws {
        #expect(try await load.execute().items.isEmpty)
        #expect(spending.reads == 0)
    }

    @Test func missingTransactionsAndMissingRatesBothMakeItIncomplete() async throws {
        try await budgets.set(budget(), for: "Groceries")
        spending.set([entry("-10.00")])
        #expect(try await load.execute().isComplete)
        spending.set([entry("-10.00")], isComplete: false, isStale: true)
        #expect(try await load.execute().isComplete == false)
        #expect(try await load.execute().isStale)
        spending.set([entry("-10.00", .sar)])
        #expect(try await load.execute().isComplete == false)
    }
}
