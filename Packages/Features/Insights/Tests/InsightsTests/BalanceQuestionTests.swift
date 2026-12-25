import Testing
@testable import Insights

/// What there is, or may be spent, is a balance or a budget. No figure of past spending answers it.
struct BalanceQuestionTests {
    private let parser = RulesQuestionParser(context: QuestionContext(
        merchants: ["Carrefour", "Rewe", "Uber", "May"], accounts: [LedgerAccount(id: "a", name: "Savings")]
    ))

    @Test(arguments: [
        "How much I may spend on food", "How much may the rent cost", "How much may my rent cost",
        "How much may rent cost me", "What may the food cost", "How much may I have spent",
        "How much money have I for spending", "How much money have I for payments",
        "How much money I have for expenses", "How much have I for food expenses",
        "How much money is in my account for spending", "How much money has my account for spending",
        "What is in my account for food payments", "How much is in my Savings for spending",
        "How much money is for spending", "How much is for expenses", "How much have I for rent cost",
        "Wie viel Geld ist auf dem Konto für Ausgaben", "Wie viel Geld ist für Ausgaben",
        "Wie viel ist auf meinem Konto für Zahlungen", "Wie viel Geld ist in meinem Konto für die Miete Kosten",
        "Wie viel ist für Ausgaben", "Wie viel ist in Savings für Ausgaben",
        "في كام في الحساب للمصاريف", "كام فلوس في حساب مصاريف", "كام في الحساب من فلوس المصاريف",
        "How much was paid to my account", "What was paid to my savings", "How much is paid to me",
        "في كام للمصاريف", "Wie viel ist für die Ausgaben", "Wie viel ist für meine Ausgaben",
        "How much did I pay to my savings", "How much have I paid to Savings", "How much did I spend for Savings",
        "Wie viel habe ich auf Savings gezahlt", "دفعت كام على Savings",
        "How much have I للمصاريف", "كام have I مصاريف", "كام money للمصاريف"
    ])
    func isRefused(question: String) {
        #expect(parser.parse(question) == nil)
        #expect(parser.draft(question) == nil)
    }

    /// The same words in a question about what was paid.
    @Test(arguments: [
        "How much money did I spend on food", "How much money have I spent", "How much have I paid for rent",
        "How much money did I pay for rent from my account", "How much did I spend from my Savings",
        "What did the rent cost", "How much has rent cost me", "How much did the food cost in May",
        "What expenses did I have last month", "How many payments did I have", "How much money did the rent cost",
        "How much was paid to Carrefour",
        "How much was spent from my account",
        "Wie viel Geld habe ich für Miete ausgegeben", "Was hat die Miete gekostet",
        "Wie viel habe ich von Savings ausgegeben",
        "صرفت كام فلوس على الاكل", "دفعت كام من الحساب", "كام فلوس صرفت في May", "صرفت كام على food"
    ])
    func isStillAnswered(question: String) {
        #expect(parser.parse(question) != nil)
    }

    @Test func mayIsAMonthAfterATimeWord() {
        for question in ["How much did I spend in May", "صرفت كام في May", "What was my spending for May"] {
            #expect(parser.parse(question)?.period == .month(5), "\(question)")
        }
    }
}
