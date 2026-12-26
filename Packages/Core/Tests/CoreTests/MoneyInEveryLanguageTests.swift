import Foundation
import Testing
@testable import Core

/// Every currency in every language of the app: the amount a person reads is the amount that is stored.
struct MoneyInEveryLanguageTests {
    @Test(arguments: Currency.allCases, ["en", "ar", "de"])
    func anAmountCanBeReadBack(currency: Currency, language: String) throws {
        let locale = Locale(identifier: language)
        for amount in ["1234.50", "-1234.50", "0.07", "0.00", "9999999.99"] {
            let money = try #require(Money(decimalString: amount, currency: currency))
            let text = money.formatted(locale: locale)
            let format = Decimal.FormatStyle.Currency(code: currency.rawValue, locale: locale)
            #expect(try format.parseStrategy.parse(text) == money.amount, "\(text)")
        }
    }

    @Test(arguments: Currency.allCases)
    func germanWritesACommaAndPutsTheCurrencyLast(currency: Currency) throws {
        let money = try #require(Money(decimalString: "1234.50", currency: currency))
        #expect(money.formatted(locale: Locale(identifier: "de")).hasPrefix("1.234,50"))
    }

    /// Two currencies must never look the same, for example both as "$".
    @Test(arguments: ["en", "ar", "de"])
    func noTwoCurrenciesLookAlike(language: String) {
        let texts = Currency.allCases.map {
            Money(amount: 5, currency: $0).formatted(locale: Locale(identifier: language))
        }
        #expect(Set(texts).count == Currency.allCases.count, "\(texts)")
    }
}
