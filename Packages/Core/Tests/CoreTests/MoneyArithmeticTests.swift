import Foundation
import Testing
@testable import Core

struct MoneyArithmeticTests {
    @Test(arguments: ["0", "12.50", "-12.50", "0.01", "123456789012.99"])
    func parsesAServerAmount(text: String) throws {
        let money = try #require(Money(decimalString: text, currency: .eur))
        #expect(money.amount == dec(text))
    }

    /// The last two are digits with another mark on them. The system's parser stops there and would call "5️⃣0" five.
    @Test(arguments: [
        "", " 1", "1,50", "1.", ".5", "1.234", "1e3", "abc", "12abc", "١٢", "+1", "--1", "NaN",
        "1\u{0301}2", "5\u{FE0F}\u{20E3}0"
    ])
    func refusesAnythingElse(text: String) {
        #expect(Money(decimalString: text, currency: .eur) == nil)
    }

    @Test(arguments: ["0", "12.50", "-12.50", "0.01", "99999999999.99"])
    func minorUnitsRoundTrip(text: String) throws {
        let money = try #require(Money(decimalString: text, currency: .usd))
        let minor = try #require(money.minorUnits)
        #expect(Money(minorUnits: minor, currency: .usd) == money)
    }

    @Test func minorUnitsAreCents() {
        #expect(Money(amount: dec("-12.5"), currency: .usd).minorUnits == -1250)
    }

    @Test func fractionsOfACentHaveNoMinorUnits() {
        #expect(Money(amount: dec("0.001"), currency: .usd).minorUnits == nil)
    }

    @Test func tooLargeForMinorUnitsIsNil() {
        #expect(Money(amount: dec("100000000000000000000"), currency: .usd).minorUnits == nil)
    }

    @Test(arguments: [("0.125", "0.13"), ("-0.125", "-0.13"), ("0.124", "0.12"), ("2.5", "2.5")])
    func roundsHalvesAwayFromZero(input: String, expected: String) {
        #expect(Money(amount: dec(input), currency: .eur).rounded().amount == dec(expected))
    }

    @Test func subtractsSameCurrencyOnly() {
        let five = Money(amount: 5, currency: .eur)
        #expect(five.subtracting(Money(amount: 7, currency: .eur)) == Money(amount: -2, currency: .eur))
        #expect(five.subtracting(Money(amount: 1, currency: .usd)) == nil)
    }

    @Test func sumsOneCurrencyAndRefusesAMix() {
        let items = [Money(amount: dec("0.1"), currency: .eur), Money(amount: dec("0.2"), currency: .eur)]
        #expect(Money.sum(items, in: .eur) == Money(amount: dec("0.3"), currency: .eur))
        #expect(Money.sum([], in: .eur) == Money(amount: 0, currency: .eur))
        #expect(Money.sum(items + [Money(amount: 1, currency: .usd)], in: .eur) == nil)
    }

    @Test func convertsAtFullPrecision() throws {
        let rate = ExchangeRate(from: .usd, to: .eur, rate: dec("0.925"))
        let converted = try #require(Money(amount: dec("0.01"), currency: .usd).converted(using: rate))
        #expect(converted == Money(amount: dec("0.00925"), currency: .eur))
    }

    @Test func refusesARateForAnotherCurrency() {
        let rate = ExchangeRate(from: .usd, to: .eur, rate: 1)
        #expect(Money(amount: 1, currency: .aed).converted(using: rate) == nil)
    }
}
