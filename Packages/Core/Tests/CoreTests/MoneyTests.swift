import Foundation
import Testing
@testable import Core

struct MoneyTests {
    let enUS = Locale(identifier: "en_US")

    @Test func formatsUSDInEnglish() {
        let money = Money(amount: dec("1234.5"), currency: .usd)
        #expect(money.formatted(locale: enUS) == "$1,234.50")
    }

    @Test func formatsEURInEnglish() {
        let money = Money(amount: dec("10"), currency: .eur)
        #expect(money.formatted(locale: enUS) == "€10.00")
    }

    @Test func zeroIsFormatted() {
        let money = Money(amount: 0, currency: .usd)
        #expect(money.formatted(locale: enUS) == "$0.00")
        #expect(money.isZero)
    }

    @Test func negativeIsFormatted() {
        let money = Money(amount: dec("-5"), currency: .usd)
        #expect(money.formatted(locale: enUS) == "-$5.00")
        #expect(money.isNegative)
    }

    @Test func displayRoundsToTheCurrencyDecimals() {
        #expect(Money(amount: dec("0.126"), currency: .usd).formatted(locale: enUS) == "$0.13")
        #expect(Money(amount: dec("0.124"), currency: .usd).formatted(locale: enUS) == "$0.12")
    }

    @Test func largeValueKeepsPrecision() {
        let money = Money(amount: dec("123456789.99"), currency: .usd)
        #expect(money.formatted(locale: enUS) == "$123,456,789.99")
    }

    @Test func arabicEgyptUsesArabicIndicDigits() {
        let money = Money(amount: dec("1234.5"), currency: .egp)
        let text = money.formatted(locale: Locale(identifier: "ar_EG"))
        #expect(text.contains("١"))
        #expect(!text.contains("1"))
    }

    @Test(arguments: Currency.allCases)
    func everyCurrencyFormats(currency: Currency) {
        let text = Money(amount: 1, currency: currency).formatted(locale: enUS)
        #expect(!text.isEmpty)
    }

    @Test func addsSameCurrency() {
        let sum = Money(amount: 1, currency: .eur).adding(Money(amount: 2, currency: .eur))
        #expect(sum == Money(amount: 3, currency: .eur))
    }

    @Test func refusesToAddMixedCurrency() {
        #expect(Money(amount: 1, currency: .eur).adding(Money(amount: 2, currency: .usd)) == nil)
    }

    @Test func decimalDoesNotDriftLikeDouble() {
        let sum = Money(amount: dec("0.1"), currency: .usd)
            .adding(Money(amount: dec("0.2"), currency: .usd))
        #expect(sum?.amount == dec("0.3"))
    }
}
