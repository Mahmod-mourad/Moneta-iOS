import Core
import Foundation
@testable import Receipts
import Testing

struct ReaderTests {
    private let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Cairo") ?? .gmt
        return calendar
    }()

    private func day(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day)) ?? .distantPast
    }

    @Test(arguments: [
        ("1,234.50", "1234.50"), ("1.234,50", "1234.50"), ("١٢٣٤٫٥٠", "1234.50"), ("١٬٢٣٤٫٥٠", "1234.50"),
        ("1'234.50", "1234.50"), ("12.5", "12.5"), ("1,234,567.89", "1234567.89"), ("۴۵٫۰۰", "45.00"), ("€7", "7"),
        ("1.234", "1234"), ("EGP 45.00", "45.00"), ("45.00ج.م", "45.00")
    ])
    func readsAmounts(text: String, expected: String) throws {
        let amounts = AmountReader.amounts(in: DigitText.normalized(text))
        #expect(amounts.map(\.value) == [try #require(Decimal(string: expected))])
    }

    @Test(arguments: ["12:45", "24.12.2026", "2026-12-24", "15%", "+20-100-1234", "123456789012", "12/24"])
    func doesNotReadOtherNumbersAsAmounts(text: String) {
        #expect(AmountReader.amounts(in: text).isEmpty, "\(AmountReader.amounts(in: text))")
    }

    @Test func aMarkBeforeThreeDigitsIsNotCertain() {
        #expect(AmountReader.amounts(in: "1.234").first?.isCertain == false)
        #expect(AmountReader.amounts(in: "1.234,50").first?.isCertain == true)
    }

    @Test(arguments: [
        ("TOTAL 45.00 EGP", [Currency.egp]), ("45 L.E.", [.egp]), ("٤٥ جنيه", [.egp]), ("AED 12", [.aed]),
        ("Dhs.12", [.aed]),
        ("12.00 SR", [.sar]), ("١٢ ر.س", [.sar]), ("€5", [.eur]), ("$5", [.usd]), ("Israel dhal", []), ("Total 5", [])
    ])
    func readsCurrencies(text: String, expected: [Currency]) {
        #expect(CurrencyReader.currencies(in: DigitText.normalized(text)) == expected)
    }

    @Test(arguments: [
        "2026-12-05", "05/12/26 14:02", "5 Dec 2026", "December 5, 2026", "5. Dezember 2026",
        "٥ ديسمبر ٢٠٢٦", "2026/12/5", "05-Dec-26", "Dec 5 26 18:40", "5. Dez. 26"
    ])
    func readsDates(text: String) {
        let now = day(2026, 12, 24)
        let found = DateReader.dates(in: DigitText.normalized(text), now: now, calendar: calendar)
        #expect(found.max { $0.score < $1.score }?.date == day(2026, 12, 5), "\(found)")
    }

    @Test func dayAndMonthInDoubtGiveBoth() {
        let found = DateReader.dates(in: "03/04/2026", now: day(2026, 12, 24), calendar: calendar)
        #expect(found.map(\.date) == [day(2026, 4, 3), day(2026, 3, 4)])
        #expect(DateReader.dates(in: "12/24/2026", now: day(2026, 12, 24), calendar: calendar).map(\.score) == [0.9])
    }

    /// 2026 or 2021: the year can be first or last. The newer one is more likely on a receipt, and neither is certain.
    @Test(arguments: ["26-12-21", "26/12/21"]) func aShortYearInDoubtGivesBoth(text: String) {
        let found = DateReader.dates(in: text, now: day(2026, 12, 24), calendar: calendar)
        #expect(found.max { $0.score < $1.score }?.date == day(2026, 12, 21))
        #expect(found.map(\.date).contains(day(2021, 12, 26)))
        #expect(found.allSatisfy { $0.score < 0.75 })
    }

    @Test func aShortYearAtTheEndIsCertainWhenItIsTheNewest() {
        let found = DateReader.dates(in: "21/12/26", now: day(2026, 12, 24), calendar: calendar)
        #expect(found == [DateReader.Found(date: day(2026, 12, 21), score: 0.9)])
    }

    @Test(arguments: ["Market 12 2026", "12 Marketing 2026", "12 Decaf 2026", "21 Dec 18:40", "3 Mar 18.50"])
    func aWordThatOnlyBeginsLikeAMonthIsNotOne(text: String) {
        #expect(DateReader.dates(in: text, now: day(2026, 12, 24), calendar: calendar).isEmpty)
    }

    @Test(arguments: ["31/02/2026", "24/12/2031", "24/12/2009", "99/99/2026"])
    func leavesOutImpossibleDates(text: String) {
        #expect(DateReader.dates(in: text, now: day(2026, 12, 24), calendar: calendar).isEmpty)
    }
}
