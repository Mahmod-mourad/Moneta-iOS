import Foundation
import Testing
@testable import Insights

struct BankAssistantStringsTests {
    private let english = Locale(identifier: "en")

    @Test(arguments: ["en", "ar", "de"])
    func everyStateIsAnnouncedInWords(language: String) {
        let states = BankLookUp.allCases.map { BankAssistantViewModel.State.asking($0) }
            + BankProblem.allCases.map { .failed($0) }
            + [.asking(nil), .answered(BankAnswer(text: nil, figures: [], hasUnreadable: false))]
            + [.answered(BankAnswer(text: nil, figures: [oneBalance], hasUnreadable: false))]
        let texts = states.map { BankAssistantStrings.announcement($0, locale: Locale(identifier: language)) }
        for text in texts {
            #expect(text?.isEmpty == false)
            #expect(text?.contains("insights.") == false)
        }
        #expect(Set(texts).count == states.count)
        #expect(BankAssistantStrings.announcement(.idle, locale: english) == nil)
    }

    @Test func anAmountStaysWithItsCurrency() {
        let text = "أنفقت 200.17 EUR و-551.29 USD من 2026-11-01، أي 12%.".withIsolatedNumbers
        for piece in ["200.17 EUR", "-551.29 USD", "2026-11-01", "12%"] {
            #expect(text.contains("\u{2066}\(piece)\u{2069}"), "\(piece)")
        }
        #expect("€20.00 at 14:05".withIsolatedNumbers == "\u{2066}€20.00\u{2069} at \u{2066}14:05\u{2069}")
        #expect("No number here".withIsolatedNumbers == "No number here")
    }

    /// The bank's days have no time. In the west of Greenwich, midnight would be the day before.
    @Test func aDayIsTheSameEverywhere() {
        #expect(day("2026-11-01").asBankDay(in: english) == "Nov 1, 2026")
    }
}
