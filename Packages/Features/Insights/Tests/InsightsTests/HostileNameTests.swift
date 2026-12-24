import Foundation
import Testing
@testable import Insights

/// 200.00 at Carrefour in November, 10.00 in December, and one row of 1.00 whose shop has a crafted name.
private struct CraftedLedger: LedgerRepository {
    var shop: String?
    var account: String?

    func ledger(since date: Date) async throws -> Ledger {
        var rows = [
            entry("1", "2026-11-10", "-200.00", merchant: "Carrefour"),
            entry("2", "2026-12-02", "-10.00", merchant: "Carrefour")
        ]
        if let shop { rows.append(entry("3", "2026-12-03", "-1.00", merchant: shop)) }
        return Ledger(entries: rows, isComplete: true, isStale: false)
    }

    func accounts() async throws -> [LedgerAccount] {
        [LedgerAccount(id: "a", name: "Savings")] + (account.map { [LedgerAccount(id: "b", name: $0)] } ?? [])
    }
}

/// A name may make a question be refused. It must never change the figure of one the app can read.
struct HostileNameTests {
    private func outcome(_ question: String, _ ledger: CraftedLedger) async throws -> AskOutcome {
        var useCase = AnswerSpendingQuestionUseCase(repository: ledger, rules: RulesInterpreter())
        useCase.now = { day("2026-12-23") }
        useCase.calendar = utc
        return try await useCase.execute(question)
    }

    @Test(arguments: [
        ("Carrefour last month", "how much did I spend at Carrefour last month"),
        ("Carrefour in November", "how much did I spend at Carrefour in November"),
        ("Carrefour for dining", "how much did I spend at Carrefour for dining"),
        ("Carrefour total", "how much did I spend at Carrefour total"),
        ("Carrefour from my Savings", "how much did I spend at Carrefour from my Savings last month"),
        ("Carrefour الشهر اللي فات", "صرفت كام في Carrefour الشهر اللي فات")
    ])
    func aShopNamedLikeAReadableQuestionNeverChangesTheFigure(name: String, question: String) async throws {
        let plain = try await outcome(question, CraftedLedger())
        let hostile = try await outcome(question, CraftedLedger(shop: name))
        #expect(plain != .unclear(.available), "The test needs a question that is read without the name")
        guard hostile != .unclear(.available) else { return }
        guard case let .answer(before) = plain, case let .answer(after) = hostile else {
            Issue.record("Expected two answers"); return
        }
        #expect(after.query == before.query)
        #expect(after.figures.map(\.amount) == before.figures.map(\.amount))
    }

    @Test func anAccountNamedLikeAPeriodNeverChangesTheFigure() async throws {
        let question = "how much did I spend from my Savings last month"
        #expect(try await outcome(question, CraftedLedger()) != .unclear(.available))
        #expect(try await outcome(question, CraftedLedger(account: "Savings last month")) == .unclear(.available))
    }

    @Test(arguments: [
        ("anything over 100", "how much did I spend on anything over 100"),
        ("all except", "how much did I spend on all except rent"),
        ("weekdays", "how much did I spend weekdays"), ("Zara november", "how much did I spend at Zara November")
    ])
    func aRefusedQuestionStaysRefused(name: String, question: String) async throws {
        #expect(try await outcome(question, CraftedLedger(shop: name)) == .unclear(.available))
        #expect(try await outcome(question, CraftedLedger(account: name)) == .unclear(.available))
    }

    @Test func aLongerRealNameIsStillReadWhole() {
        let parser = RulesQuestionParser(context: QuestionContext(
            merchants: ["Shop 1", "Shop 2", "Dean and David", "Dean"], accounts: []
        ))
        #expect(parser.parse("how much did I spend at Shop 1")?.merchant == "Shop 1")
        #expect(parser.parse("how much did I spend at Dean and David")?.merchant == "Dean and David")
        #expect(parser.parse("how much did I spend at Dean")?.merchant == "Dean")
    }
}
