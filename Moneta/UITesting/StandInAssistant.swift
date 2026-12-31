#if DEBUG
    import Foundation
    import MonetaNetworking

    /// The bank's assistant in UI tests. What it says depends on one word in the question.
    struct StandInAssistant: StandInPart {
        func handles(_ path: String) -> Bool { path == "/assistant/questions" }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            let question = String(bytes: request.httpBody ?? Data(), encoding: .utf8) ?? ""
            let answer = Self.answers.first { question.contains($0.word) }?.answer ?? Self.spending
            return HTTPResponse(status: 200, data: Data(answer.utf8))
        }

        private static let answers = [
            (word: "ompare", answer: comparison), (word: "udget", answer: budgets), (word: "Why", answer: help),
            (word: "hop", answer: payments), (word: "busy", answer: busy)
        ]

        private static let busy = "event: problem\ndata: {\"code\":\"assistant_busy\"}\n\n"

        private static func answer(_ tool: String, text: String, _ result: String) -> String {
            """
            : hello

            event: step
            data: {"tool":"\(tool)"}

            event: answer
            data: {"text":\(text),"cards":[{"tool":"\(tool)","result":\(result.replacing("\n", with: ""))}]}


            """
        }

        private static let spending = answer("get_spending", text: #""أنفقت 262.45 EUR, 48.20 USD.""#, """
        {"from":"2026-11-01","to":"2026-11-30","category":"all",
        "totals":[{"amount":"262.45","currency":"EUR"},{"amount":"48.20","currency":"USD"}],
        "by_category":[{"category":"Groceries","amount":"182.30","currency":"EUR","payments":6},
        {"category":"Dining","amount":"80.15","currency":"EUR","payments":2},
        {"category":"Travel","amount":"48.20","currency":"USD","payments":1}]}
        """)

        private static let comparison = answer(
            "compare_spending", text: #""You spent 82.45 EUR more on dining in November than in October.""#, """
            {"first_period":{"from":"2026-10-01","to":"2026-10-31"},
            "second_period":{"from":"2026-11-01","to":"2026-11-30"},"category":"Dining",
            "comparison":[{"currency":"EUR","first":"180.00","second":"262.45"}]}
            """
        )

        /// The words had an amount that no tool gave, so the bank held them back.
        private static let budgets = answer("get_budgets", text: "null", """
        {"budgets":[{"category":"Dining","limit":"160.00","spent":"201.40","currency":"EUR"},
        {"category":"Transport","limit":"60.00","spent":"22.10","currency":"EUR"}]}
        """)

        private static let help = answer("search_help", text: #""The bank holds a price for 30 seconds only.""#, """
        {"pages":[{"id":"price","title":"Why a price runs out",
        "text":"An exchange rate changes all the time, so the bank holds the price of a transfer for 30 seconds."}]}
        """)

        private static let payments = answer("find_payments", text: #""These are the newest of 14 payments.""#, """
        {"payments":[
        {"day":"2026-12-02","merchant":"Carrefour","category":"Groceries","amount":"-54.10","currency":"EUR"},
        {"day":"2026-11-28","merchant":"Carrefour","category":"Groceries","amount":"-31.75","currency":"EUR"}],
        "found":14}
        """)
    }
#endif
