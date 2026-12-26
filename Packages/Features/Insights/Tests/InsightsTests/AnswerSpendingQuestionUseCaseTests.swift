import Foundation
import Testing
@testable import Insights

private struct StubLedger: LedgerRepository {
    var isComplete = true
    func ledger(since date: Date) async throws -> Ledger {
        Ledger(entries: [entry("1", "2026-12-02", "-4.00")], isComplete: isComplete, isStale: false)
    }
    func accounts() async throws -> [LedgerAccount] { [] }
}

/// A shop that was last visited two months ago. The feed reaches only as far back as it was asked to.
private struct OldShopLedger: LedgerRepository {
    var failsFurtherBack = false

    func ledger(since date: Date) async throws -> Ledger {
        if failsFurtherBack, date < day("2026-12-01") { throw URLError(.notConnectedToInternet) }
        let all = [entry("1", "2026-12-02", "-4.00"), entry("2", "2026-10-05", "-9.00", merchant: "Rewe")]
        return Ledger(entries: all.filter { $0.bookedAt >= date }, isComplete: true, isStale: false)
    }
    func accounts() async throws -> [LedgerAccount] { [] }
}

private struct StubInterpreter: QuestionInterpreter {
    let proposal: QueryProposal?
    func interpret(_ question: String, context: QuestionContext) async throws -> QueryProposal? { proposal }
}

struct AnswerSpendingQuestionUseCaseTests {
    private func outcome(_ proposal: QueryProposal?, complete: Bool = true) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(
            repository: StubLedger(isComplete: complete), rules: StubInterpreter(proposal: proposal)
        )
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute("question")
    }

    private func ask(_ question: String, _ ledger: OldShopLedger = OldShopLedger()) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(repository: ledger, rules: RulesInterpreter())
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute(question)
    }

    /// The shop is in the history, only not in the part that was loaded.
    @Test func aShopFromEarlierMonthsIsKnown() async throws {
        guard case let .answer(answer) = try await ask("How much did I spend at Rewe in October") else {
            Issue.record("Not understood")
            return
        }
        #expect(answer.figures.map(\.amount.amount) == [9])
    }

    @Test func withoutTheEarlierMonthsTheQuestionIsStillOnlyUnclear() async throws {
        #expect(try await ask("How much did I spend at Rewe in October", OldShopLedger(failsFurtherBack: true))
            == .unclear(.available))
    }

    @Test func showsNoNumberWhenTheHistoryIsIncomplete() async throws {
        #expect(try await outcome(QueryProposal(), complete: false) == .incomplete)
    }

    @Test func anInvalidOrMissingProposalIsUnclear() async throws {
        #expect(try await outcome(nil) == .unclear(.available))
        #expect(try await outcome(QueryProposal(categories: ["Pizza"])) == .unclear(.available))
    }
}
