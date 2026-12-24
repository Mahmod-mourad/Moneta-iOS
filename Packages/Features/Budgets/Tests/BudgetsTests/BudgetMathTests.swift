import Core
import Foundation
import Testing
@testable import Budgets

struct BudgetMathTests {
    private func spent(_ entries: [BudgetEntry], of one: Budget = budget()) -> BudgetProgress? {
        BudgetCalculator.progress(of: [one], entries: entries, in: december, convert: convert).items.first
    }

    @Test func addsPaymentsOfItsCategoryOnly() {
        let result = spent([entry("-30.10"), entry("-20.20"), entry("-99.00", category: "Dining")])
        #expect(result?.spent == money("50.30"))
        #expect(result?.remaining == money("49.70"))
        #expect(result?.percent == 50)
        #expect(result?.level == .fine)
    }

    /// A fraction that never ends, such as 83.1333, once came out as 0% and no alert was given.
    @Test func thePercentageIsExactForEveryAmount() {
        for limit in stride(from: 100, through: 250_000, by: 7_919) {
            for spent in stride(from: 0, through: 300_000, by: 3_701) {
                let value = BudgetProgress(
                    budget: budget("Rent", "\(limit / 100).\(limit % 100 < 10 ? "0" : "")\(limit % 100)"),
                    spent: Money(minorUnits: Int64(spent), currency: .eur)
                )
                #expect(value.percent == min(spent * 100 / limit, 9_999), "\(spent) of \(limit)")
            }
        }
        #expect(progress("1870.50", of: "2250.00").level == .near)
    }

    @Test func aRefundLowersTheSumButNeverBelowZero() {
        #expect(spent([entry("-30.00"), entry("10.00")])?.spent == money("20.00"))
        #expect(spent([entry("-30.00"), entry("50.00")])?.spent == money("0.00"))
    }

    @Test(arguments: [
        ("2026-11-30T23:59:59Z", false), ("2026-12-01T00:00:00Z", true),
        ("2026-12-31T23:59:59Z", true), ("2027-01-01T00:00:00Z", false)
    ])
    func aMonthHasSharpEdges(date: String, counts: Bool) {
        #expect(spent([entry("-10.00", on: date)])?.spent == money(counts ? "10.00" : "0.00"))
    }

    /// 21:30 GMT on the last day of November is already December in Dubai.
    @Test func theMonthIsTheOneWhereThePersonIs() {
        let date = moment("2026-11-30T21:30:00Z")
        #expect(BudgetMonth(containing: date, calendar: calendar("Asia/Dubai")).key == "2026-12")
        #expect(BudgetMonth(containing: date, calendar: calendar()).key == "2026-11")
    }

    /// A phone in Saudi Arabia may use the Islamic calendar. The bank's months are Gregorian.
    @Test func otherCalendarsDoNotChangeTheMonth() {
        var islamic = Calendar(identifier: .islamicUmmAlQura)
        islamic.timeZone = .gmt
        #expect(BudgetMonth(containing: moment("2026-12-15T00:00:00Z"), calendar: islamic) == december)
    }

    @Test func otherCurrenciesAreConvertedAndRoundedOnce() {
        // Three times 0.005 euro. Rounded one by one it would be 0.03.
        let small = [entry("-0.01", .usd), entry("-0.01", .usd), entry("-0.01", .usd)]
        #expect(spent(small)?.spent == money("0.02"))
        #expect(spent([entry("-30.00", .usd), entry("-5.00")])?.spent == money("20.00"))
    }

    @Test func anAmountWithoutARateMakesTheResultIncomplete() {
        let result = BudgetCalculator.progress(
            of: [budget()], entries: [entry("-5.00"), entry("-5.00", .egp)], in: december, convert: convert
        )
        #expect(!result.isComplete)
        #expect(result.items.first?.spent == money("5.00"))
    }

    @Test(arguments: [
        ("79.99", 79, BudgetProgress.Level.fine), ("80.00", 80, .near), ("99.99", 99, .near),
        ("100.00", 100, .reached), ("250.00", 250, .reached)
    ])
    func thePercentageIsNeverRoundedUp(spent: String, percent: Int, level: BudgetProgress.Level) {
        #expect(progress(spent).percent == percent)
        #expect(progress(spent).level == level)
    }

    @Test func overspendingIsANegativeRemainder() {
        #expect(progress("130.00").remaining == money("-30.00"))
    }

    @Test func aHugeOverspendDoesNotCrash() {
        #expect(progress("9999999.00", of: "0.01").percent == 9_999)
    }

    @Test(arguments: [("250", "250.00"), ("٢٥٠٫٥", "250.50"), ("12,30", "12.30"), (" 9 999 ", "9999.00")])
    func readsWhatPeopleType(text: String, expected: String) throws {
        #expect(try BudgetRules.limit(from: text, in: .eur) == money(expected))
    }

    @Test(arguments: [
        ("", BudgetRules.LimitIssue.missing), ("0", .invalid), ("-5", .invalid), ("1.234", .invalid), ("abc", .invalid),
        ("10000000", .tooLarge)
    ])
    func refusesWhatIsNoLimit(text: String, issue: BudgetRules.LimitIssue) {
        #expect(throws: issue) { try BudgetRules.limit(from: text, in: .eur) }
    }
}
