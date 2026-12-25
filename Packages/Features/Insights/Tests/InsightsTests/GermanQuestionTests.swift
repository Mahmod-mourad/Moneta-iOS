import Foundation
import Testing
@testable import Insights

struct GermanQuestionTests {
    private func parser(_ merchants: [String] = []) -> RulesQuestionParser {
        RulesQuestionParser(context: QuestionContext(
            merchants: merchants, accounts: [LedgerAccount(id: "a", name: "Savings")]
        ))
    }

    /// The examples on the Ask screen are promises, so each one has to be read without the model.
    @Test(arguments: ["en", "ar", "de"], ["food", "rent", "largest"])
    func theExampleOnTheScreenIsUnderstood(language: String, example: String) {
        let question = InsightsStrings.string("insights.example.\(example)", locale: Locale(identifier: language))
        let proposal = parser().parse(question)
        let expected: [String: QueryProposal] = [
            "food": QueryProposal(categories: ["Dining", "Groceries"], period: .lastMonth),
            "rent": QueryProposal(categories: ["Rent"], period: .thisMonth),
            "largest": QueryProposal(categories: ["Shopping"], period: .thisYear, aggregate: .largest)
        ]
        #expect(proposal?.categories == expected[example]?.categories)
        #expect(proposal?.period == expected[example]?.period)
        #expect(proposal?.aggregate == expected[example]?.aggregate)
    }

    @Test(arguments: [
        ("Wie viel habe ich im März ausgegeben?", [], SpendingPeriod.month(3), SpendingAggregate.total),
        ("Wie oft habe ich dieses Jahr für Taxi bezahlt?", ["Transport"], .thisYear, .count),
        ("Durchschnitt Restaurants letzten Monat", ["Dining"], .lastMonth, .average),
        ("Was hat die Miete dieses Jahr gekostet", ["Rent"], .thisYear, .total),
        ("Wie viel Gehalt habe ich diesen Monat bekommen?", ["Income"], .thisMonth, .total),
        ("Was habe ich in den letzten 7 Tagen ausgegeben", [], .lastDays(7), .total),
        ("Wie hoch waren meine Ausgaben im November?", [], .month(11), .total)
    ])
    func readsGerman(
        question: String, categories: [String], period: SpendingPeriod, aggregate: SpendingAggregate
    ) {
        let proposal = parser().parse(question)
        #expect(proposal?.categories == categories)
        #expect(proposal?.period == period)
        #expect(proposal?.aggregate == aggregate)
    }

    /// "über" and the shop "Uber" are the same word once accents are gone, so the shop has to stay readable.
    @Test(arguments: [
        ("Rewe", "Wie viel habe ich bei Rewe ausgegeben"), ("Uber", "Wie viel habe ich bei Uber ausgegeben"),
        ("Apple Store", "Wie viel habe ich im Apple Store ausgegeben"),
        ("Post", "Wie viel habe ich bei der Post ausgegeben")
    ])
    func aShopIsReadAfterAGermanPlaceWord(name: String, question: String) {
        #expect(parser([name]).parse(question)?.merchant == name)
    }

    @Test(arguments: [
        "Wie viel habe ich außer Miete ausgegeben", "Wie viel habe ich ohne Miete ausgegeben",
        "Wie viel habe ich über 100 ausgegeben", "Wie viel habe ich gestern ausgegeben",
        "Wie viel habe ich nicht für Miete ausgegeben", "Wie viel Geld habe ich",
        "Wie viel Geld habe ich auf dem Konto", "Wie viel habe ich seit März ausgegeben",
        "Wie viel habe ich diesen Monat und letzten Monat ausgegeben", "Miete"
    ])
    func givesUpOnWhatItCannotAnswer(question: String) {
        #expect(parser().parse(question) == nil)
        // A shop called like the word that was refused changes nothing.
        for word in question.split(separator: " ") { #expect(parser([String(word)]).parse(question) == nil) }
    }

    /// Each of these is made of words that are harmless in one language and mean something else in the other. Reading
    /// them with both at once gave all spending, or food, as a confident answer.
    @Test(arguments: [
        "How much did I spend on a hat?", "How much did I spend on fur?", "How much did I spend at MIT?",
        "How much did I spend on a war", "How much did I spend in Essen", "How much did I spend on das",
        "Wie viel habe ich in Essen ausgegeben?", "Wie viel habe ich bei Essen ausgegeben",
        "Wie viel habe ich on ausgegeben", "Wie viel did I spend"
    ])
    func aWordOfAnotherLanguageIsNotSkipped(question: String) {
        #expect(parser().parse(question) == nil)
    }

    /// How many there are is not how many payments were booked. English refuses "do I have" for the same reason.
    @Test(arguments: [
        "Wie viele Abos habe ich?", "Wie viele Rechnungen habe ich diesen Monat", "Wie viel Miete habe ich",
        "Wie viel Geld habe ich für Ausgaben", "Wie viel habe ich für die Zahlung",
        "Wie viel habe ich in der Essen ausgegeben"
    ])
    func havingIsNotSpending(question: String) {
        #expect(parser().parse(question) == nil)
    }

    @Test func aShopCalledLikeAGermanWordIsStillReadInEnglish() {
        #expect(parser(["MIT"]).parse("How much did I spend at MIT")?.merchant == "MIT")
    }
}
