import Foundation
import Testing
@testable import Insights

/// The examples on the screen are Egyptian, and the rest of the app speaks Standard Arabic. A question in that has to be
/// read as well, and so do the first words that people in the Gulf would use.
struct ArabicQuestionTests {
    private let parser = RulesQuestionParser(context: QuestionContext(
        merchants: ["Carrefour", "كارفور"], accounts: [LedgerAccount(id: "a", name: "Savings")]
    ))

    @Test(arguments: [
        ("كم صرفت هذا الشهر؟", [], SpendingPeriod.thisMonth, SpendingAggregate.total),
        ("كم أنفقت على المطاعم الشهر الماضي؟", ["Dining"], .lastMonth, .total),
        ("كم أنفقت خلال آخر ٣٠ يومًا؟", [], .lastDays(30), .total),
        ("كم دفعت في ديسمبر؟", [], .month(12), .total),
        ("كم صرفتُ على الإيـجار؟", ["Rent"], .thisMonth, .total),
        ("ما هو مجموع مصاريفي هذا العام؟", [], .thisYear, .total),
        ("ما أكبر عملية شراء هذا الشهر؟", [], .thisMonth, .largest),
        ("كم مرة دفعت للمواصلات هذا الشهر؟", ["Transport"], .thisMonth, .count),
        ("كم راتبي هذا الشهر؟", ["Income"], .thisMonth, .total),
        ("كم دخلي الشهر الماضي؟", ["Income"], .lastMonth, .total)
    ])
    func readsStandardArabic(
        question: String, categories: [String], period: SpendingPeriod, aggregate: SpendingAggregate
    ) {
        expect(question, categories, period, aggregate)
    }

    @Test(arguments: [
        ("وش صرفت هالشهر؟", [], SpendingPeriod.thisMonth, SpendingAggregate.total),
        ("قديش صرفت هالسنة", [], .thisYear, .total),
        ("شو صرفت على المطاعم الشهر الماضي", ["Dining"], .lastMonth, .total),
        ("شكثر دفعت الشهر هذا؟", [], .thisMonth, .total),
        ("مصاريفي كام الشهر ده", [], .thisMonth, .total),
        ("صرفت قد إيه على المواصلات", ["Transport"], .thisMonth, .total),
        ("مرتبي كام الشهر الي فات", ["Income"], .lastMonth, .total),
        ("أكبر مبلغ دفعته السنة دي", [], .thisYear, .largest),
        ("دفعت كام عملية الشهر ده", [], .thisMonth, .count)
    ])
    func readsEverydayArabic(
        question: String, categories: [String], period: SpendingPeriod, aggregate: SpendingAggregate
    ) {
        expect(question, categories, period, aggregate)
    }

    @Test(arguments: ["كم أنفقت في كارفور؟", "دفعت كام عند كارفور", "كم صرفت من كارفور هذا الشهر"])
    func aShopIsReadAfterAnArabicPlaceWord(question: String) {
        #expect(parser.parse(question)?.merchant == "كارفور")
    }

    /// What there is, what must be paid, what is left out, and a "ما" that says "not".
    @Test(arguments: [
        "كم رصيدي؟", "كم في الحساب؟", "كم فلوس في الحساب للمصاريف", "في كم للمصاريف", "كم يجب أن أدفع؟",
        "كم باقي من الميزانية؟", "كم صرفت غير المطاعم؟", "كم أنفقت باستثناء الإيجار؟", "كم صرفت أمس؟",
        "كم صرفت أكثر من 100؟", "ما صرفت هذا الشهر", "كم ما أنفقت", "كم صرفت هذا الشهر والشهر الماضي؟",
        "كم دفعت على Savings", "كم سعر الصرف؟", "راتبي ومصاريفي كم"
    ])
    func whatItCannotAnswerIsStillRefused(question: String) {
        let proposal = parser.parse(question)
        let context = QuestionContext(merchants: [], accounts: [])
        let resolver = PeriodResolver(now: day("2026-12-23"), calendar: utc)
        #expect(proposal.flatMap(QueryValidator(context: context, resolver: resolver).query) == nil)
    }

    /// The names under the figures and in the filter are the first words that a person will try.
    @Test(arguments: ["en", "ar", "de"], Categories.all)
    func everyCategoryOnTheScreenIsUnderstood(language: String, category: String) {
        let name = InsightsStrings.categoryName(category, locale: Locale(identifier: language))
        let starts = ["en": "How much did I spend on", "ar": "كم صرفت على", "de": "Wie viel ausgegeben für"]
        #expect(parser.parse("\(starts[language] ?? "") \(name)")?.categories == [category], "\(name)")
    }

    private func expect(
        _ question: String, _ categories: [String], _ period: SpendingPeriod, _ aggregate: SpendingAggregate
    ) {
        let proposal = parser.parse(question)
        #expect(proposal?.categories == categories)
        #expect(proposal?.period == period)
        #expect(proposal?.aggregate == aggregate)
    }
}
