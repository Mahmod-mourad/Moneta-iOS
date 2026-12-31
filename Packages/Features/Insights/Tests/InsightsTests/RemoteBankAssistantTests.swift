import Core
import Foundation
import MonetaNetworking
import Synchronization
import Testing
@testable import Insights

struct RemoteBankAssistantTests {
    private func ask(_ server: BankServer, _ question: String = "How much is left?") async throws -> BankAnswer {
        try await AskBankUseCase(
            assistant: server.assistant(), timeZone: { TimeZone(identifier: "Africa/Cairo") ?? .gmt }
        ).execute(question) { _ in }
    }

    private func figures(_ tool: String, _ result: String) async throws -> BankFigures? {
        let answer = try await ask(BankServer(200, answerEvent(#"{"tool":"\#(tool)","result":\#(result)}"#)))
        #expect(answer.hasUnreadable == answer.figures.isEmpty)
        return answer.figures.first
    }

    @Test func sendsTheQuestionAndTheTimeZoneAndNothingElse() async throws {
        let server = BankServer(200, answerEvent(""))
        _ = try await ask(server, String(repeating: "a", count: 600))
        let sent = try #require(server.requests.first)
        #expect(sent.url?.path == "/assistant/questions")
        #expect(sent.timeoutInterval == 30)
        let body = try #require(try JSONSerialization.jsonObject(with: sent.httpBody ?? Data()) as? [String: String])
        #expect(body == ["question": String(repeating: "a", count: 500), "timeZone": "Africa/Cairo"])
    }

    @Test func saysWhatTheBankIsLookingUp() async throws {
        let steps = ["get_spending", "read_minds"].map { "event: step\ndata: {\"tool\":\"\($0)\"}\n\n" }
        let server = BankServer(200, ": hello\n\n" + steps.joined() + answerEvent(""))
        let heard = Mutex<[BankLookUp]>([])
        _ = try await server.assistant().ask("?", timeZone: .gmt) { lookUp in heard.withLock { $0.append(lookUp) } }
        #expect(heard.withLock { $0 } == [.spending, .other])
    }

    @Test func readsBalancesAndSpending() async throws {
        #expect(try await figures("get_balances", #"""
        {"accounts":[{"name":"Main Account","amount":"4820.35","currency":"EUR"}],
         "totals":[{"amount":"4820.35","currency":"EUR"}]}
        """#.oneLine) == oneBalance)
        #expect(try await figures("get_spending", #"""
        {"from":"2026-11-01","to":"2026-11-30","category":"all","totals":[{"amount":"200.17","currency":"EUR"}],
         "by_category":[{"category":"Dining","amount":"200.17","currency":"EUR","payments":5}]}
        """#.oneLine) == .spending(BankSpending(
            days: BankDays(first: day("2026-11-01"), last: day("2026-11-30")), category: nil,
            totals: [money("200.17")],
            byCategory: [BankCategorySpending(category: "Dining", payments: 5, amount: money("200.17"))]
        )))
    }

    @Test func readsComparisonsAndBudgets() async throws {
        let compared = try await figures("compare_spending", #"""
        {"first_period":{"from":"2026-10-01","to":"2026-10-31"},
         "second_period":{"from":"2026-11-01","to":"2026-11-30"},"category":"Dining",
         "comparison":[{"currency":"EUR","first":"50.00","second":"30.50"}]}
        """#.oneLine)
        guard case let .comparison(comparison) = compared else { return #expect(Bool(false), "No comparison") }
        #expect(comparison.category == "Dining" && comparison.first.first == day("2026-10-01"))
        #expect(comparison.spent.first?.difference == money("-19.50"))

        let read = try await figures("get_budgets", #"""
        {"budgets":[{"category":"Dining","limit":"100.00","spent":"120.25","currency":"EUR"}]}
        """#)
        guard case let .budgets(budgets) = read else { return #expect(Bool(false), "No budgets") }
        #expect(budgets.first?.left == money("-20.25"))
    }

    @Test func readsPaymentsAndHelp() async throws {
        #expect(try await figures("find_payments", #"""
        {"payments":[{"day":"2026-12-02","merchant":"Cafe","category":"Dining","amount":"-4.00","currency":"EUR"}],
         "found":31}
        """#.oneLine) == .payments(BankPayments(
            shown: [
                BankPayment(day: day("2026-12-02"), merchant: "Cafe", category: "Dining", amount: money("-4.00"))
            ],
            found: 31, spent: nil
        )))
        #expect(try await figures("search_help", #"{"pages":[{"id":"a","title":"Fees","text":"None."}]}"#)
            == .help([BankHelpPage(title: "Fees", text: "None.")]))
    }

    /// A rounded amount or a guessed currency would be worse than no figure.
    @Test(arguments: [
        #"{"accounts":[{"name":"A","amount":"1.005","currency":"EUR"}],"totals":[]}"#,
        #"{"accounts":[{"name":"A","amount":12.5,"currency":"EUR"}],"totals":[]}"#,
        #"{"accounts":[],"totals":[{"amount":"1.00","currency":"GBP"}]}"#,
        #"{"accounts":[]}"#
    ])
    func aCardThatCannotBeReadExactlyIsLeftOutAndSaidSo(result: String) async throws {
        #expect(try await figures("get_balances", result) == nil)
    }

    @Test func aCardOfANewerBankDoesNotHideTheOthers() async throws {
        let known = #"{"tool":"search_help","result":{"pages":[]}}"#
        let answer = try await ask(BankServer(200, answerEvent(#"{"tool":"new","result":7},"# + known, text: "null")))
        #expect(answer == BankAnswer(text: nil, figures: [.help([])], hasUnreadable: true))
    }

    @Test(arguments: [
        (404, "", BankProblem.notOffered), (429, "", .enoughAsked), (503, "", .unavailable), (400, "", .unknown),
        (200, "event: problem\ndata: {\"code\":\"assistant_busy\"}\n\n", .busy),
        (200, "event: problem\ndata: {\"code\":\"anything\"}\n\n", .unavailable),
        (200, "event: answer\ndata: {\"text\":\n\n", .unknown),
        (200, "event: step\ndata: {\"tool\":\"get_budgets\"}\n\n", .unknown)
    ])
    func everyWayToFailHasAName(status: Int, body: String, problem: BankProblem) async {
        await #expect(throws: problem) { try await ask(BankServer(status, body)) }
    }

    @Test func noConnectionAndNoAnswerAreDifferent() async {
        await #expect(throws: BankProblem.offline) { try await ask(BankServer(failing: .offline)) }
        await #expect(throws: BankProblem.timeout) { try await ask(BankServer(failing: .timeout)) }
    }
}

private extension String {
    /// An event has its data in one line.
    var oneLine: String { replacing("\n", with: " ") }
}
