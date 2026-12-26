import Core
import Foundation
import Testing
@testable import Insights

struct QueryEngineTests {
    let rows = [
        entry("1", "2026-11-01", "-10.00"), entry("2", "2026-11-30", "-0.01"),
        entry("3", "2026-12-01", "-99.00"), entry("4", "2026-11-05", "5.00"),
        entry("5", "2026-11-06", "-500.00", "Transfer"), entry("6", "2026-11-07", "-3.00", currency: .usd),
        entry("7", "2026-11-08", "2000.00", "Income")
    ]

    private func run(_ proposal: QueryProposal) -> [SpendingFigure] {
        let resolver = PeriodResolver(now: day("2026-12-23"), calendar: utc)
        let query = QueryValidator(context: context, resolver: resolver).query(from: proposal)
        return query.map { QueryEngine.run($0, on: rows) } ?? []
    }

    @Test func addsMoneyOutPerCurrencyWithoutTransfersOrIncome() {
        let figures = run(QueryProposal(period: .lastMonth))
        #expect(figures.map(\.amount) == [
            Money(minorUnits: 1001, currency: .eur), Money(minorUnits: 300, currency: .usd)
        ])
    }

    @Test func averagesAndRoundsOnce() {
        let figures = run(QueryProposal(period: .lastMonth, aggregate: .average))
        #expect(figures.first?.amount == Money(minorUnits: 501, currency: .eur))
    }

    @Test func incomeIsMoneyIn() {
        let figures = run(QueryProposal(categories: ["Income"], period: .lastMonth))
        #expect(figures.map(\.amount) == [Money(minorUnits: 200_000, currency: .eur)])
    }

    @Test func aMonthThatHasNotStartedMeansLastYears() {
        let resolver = PeriodResolver(now: day("2026-03-10"), calendar: utc)
        #expect(resolver.range(.month(11)) == day("2025-11-01")..<day("2025-12-01"))
    }

    /// A refund does not lower what was spent (ADR 020).
    @Test func aRefundIsNotSpending() {
        let figures = run(QueryProposal(categories: ["Dining"], period: .lastMonth))
        #expect(figures.first?.rows.contains { $0.id == "4" } == false)
    }

    @Test func theLargestAmountShowsOnlyItsOwnRow() {
        let figures = run(QueryProposal(period: .lastMonth, aggregate: .largest))
        #expect(figures.first?.rows.map(\.id) == ["1"])
    }

    @Test func allSpellingsOfAShopAreCounted() throws {
        let shops = ["Carrefour", "CARREFOUR", "carrefour!", "Carrefour Market"]
        let rows = shops.enumerated().map { entry("\($0)", "2026-12-02", "-1.00", merchant: $1) }
        for order in [shops, shops.reversed()] {
            let context = QuestionContext(merchants: order, accounts: [])
            let parser = RulesQuestionParser(context: context)
            let proposal = try #require(parser.parse("how much did I spend at carrefour"))
            let resolver = PeriodResolver(now: day("2026-12-23"), calendar: utc)
            let query = try #require(QueryValidator(context: context, resolver: resolver).query(from: proposal))
            #expect(QueryEngine.run(query, on: rows).map(\.amount) == [Money(minorUnits: 300, currency: .eur)])
        }
    }

    @Test func twoAccountsWithOneNameAreAmbiguous() {
        let twins = [LedgerAccount(id: "a", name: "Savings"), LedgerAccount(id: "b", name: "savings")]
        let validator = QueryValidator(
            context: QuestionContext(merchants: [], accounts: twins),
            resolver: PeriodResolver(now: day("2026-12-23"), calendar: utc)
        )
        #expect(validator.query(from: QueryProposal(accountName: "Savings")) == nil)
    }

    @Test(arguments: [
        QueryProposal(categories: ["Income", "Rent"]), QueryProposal(categories: ["Income"], asksForSpending: true),
        QueryProposal(categories: ["Pizza"]), QueryProposal(period: .month(13)),
        QueryProposal(period: .lastDays(100_000)), QueryProposal(merchant: "Nobody"),
        QueryProposal(accountName: "Nobody")
    ])
    func refusesWhatItDoesNotKnow(proposal: QueryProposal) {
        let resolver = PeriodResolver(now: day("2026-12-23"), calendar: utc)
        #expect(QueryValidator(context: context, resolver: resolver).query(from: proposal) == nil)
    }
}
