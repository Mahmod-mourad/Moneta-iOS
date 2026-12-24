import Core
import Foundation
import Testing
@testable import Insights

struct InsightsStringsTests {
    private let english = Locale(identifier: "en")
    private let arabic = Locale(identifier: "ar")

    private func answer(_ aggregate: SpendingAggregate, stale: Bool = false, empty: Bool = false) -> SpendingAnswer {
        let query = SpendingQuery(
            categories: [], range: day("2026-12-01")..<day("2027-01-01"), aggregate: aggregate,
            merchant: nil, account: nil
        )
        let rows = [
            entry("1", "2026-12-02", "-4.00"), entry("2", "2026-12-03", "-6.00"),
            entry("3", "2026-12-03", "-3.00", currency: .usd)
        ]
        return SpendingAnswer(
            query: query, figures: QueryEngine.run(query, on: empty ? [] : rows), isStale: stale, usedModel: false
        )
    }

    /// A bare "2" and "1" would not say which currency they belong to.
    @Test func aCountIsOneNumberAcrossCurrencies() {
        #expect(InsightsStrings.figures(answer(.count), locale: english) == ["3"])
        #expect(InsightsStrings.figures(answer(.total), locale: english).count == 2)
        #expect(InsightsStrings.figures(answer(.count, empty: true), locale: english).isEmpty)
    }

    @Test func anUnknownCategoryShowsTheServersWord() {
        #expect(InsightsStrings.categoryName("Uncategorized", locale: arabic) == "Uncategorized")
        #expect(InsightsStrings.categoryName("Rent", locale: arabic) == "إيجار")
        #expect(InsightsStrings.categoryName("Rent", locale: english) == "Rent")
    }

    @Test func voiceOverHearsTheAnswerAndThatItIsStale() throws {
        let fresh = try #require(InsightsStrings.announcement(.done(.answer(answer(.total))), locale: english))
        #expect(fresh.contains("10.00") && fresh.contains("3.00"))
        let saved = AskViewModel.State.done(.answer(answer(.total, stale: true)))
        let stale = try #require(InsightsStrings.announcement(saved, locale: english))
        #expect(stale.contains(InsightsStrings.string("insights.stale", locale: english)))
    }

    @Test func aTimeOutDoesNotClaimTheQuestionWasUnclear() {
        let text = InsightsStrings.announcement(.done(.unclear(.tookTooLong)), locale: english)
        #expect(text == InsightsStrings.string("insights.model.tookTooLong", locale: english))
    }

    /// A missing translation would read its key out loud.
    @Test(arguments: ["en", "ar", "de"])
    func everyStateIsAnnouncedInWords(language: String) {
        let states: [AskViewModel.State] = [
            .loading, .failed, .done(.incomplete), .done(.unclear(.turnedOff)), .done(.unclear(.notReady)),
            .done(.unclear(.switchedOff)), .done(.unclear(.tookTooLong)),
            .done(.unclear(.deviceNotEligible)), .done(.unclear(.languageUnsupported)),
            .done(.answer(answer(.average))), .done(.answer(answer(.largest, empty: true)))
        ]
        for state in states {
            let text = InsightsStrings.announcement(state, locale: Locale(identifier: language))
            #expect(text?.isEmpty == false)
            #expect(text?.contains("insights.") == false)
        }
        #expect(InsightsStrings.announcement(.idle, locale: english) == nil)
    }
}
