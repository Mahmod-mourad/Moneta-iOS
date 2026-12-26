import Core
import Foundation
import Testing
@testable import Accounts

struct PortfolioTotalTests {
    let rates = [ExchangeRate(from: .usd, to: .eur, rate: Decimal(5) / 10)]

    private func total(_ accounts: [Account]) -> Money? {
        PortfolioTotal.of(accounts, in: .eur, rates: rates)
    }

    @Test func convertsAndAdds() {
        #expect(total([account("a", "100.00"), account("b", "10.50", .usd)]) == amount("105.25"))
    }

    @Test func roundsOnceAfterAdding() {
        // Each is 0.005 EUR. Rounding first would give 0.02.
        #expect(total([account("a", "0.01", .usd), account("b", "0.01", .usd)]) == amount("0.01"))
    }

    @Test func negativeAndZeroBalances() {
        #expect(total([account("a", "-5.00"), account("b", "0")]) == amount("-5"))
    }

    @Test func noAccountsIsZero() {
        #expect(total([]) == amount("0"))
    }

    @Test func aMissingRateGivesNoTotal() {
        #expect(total([account("a", "1.00"), account("b", "1.00", .aed)]) == nil)
    }

    @Test func convertsBetweenAnyTwoCurrenciesByWayOfTheBase() {
        #expect(DemoExchangeRates.convert(amount("10.00", .usd), to: .eur) == amount("9.20"))
        // 100 AED are 25 EUR, and one SAR is 0.245 EUR.
        #expect(DemoExchangeRates.convert(amount("98.00", .aed), to: .sar) == amount("100.00", .sar))
        #expect(DemoExchangeRates.convert(amount("-1.85"), to: .egp) == amount("-100.00", .egp))
        #expect(DemoExchangeRates.convert(amount("7.77", .egp), to: .egp) == amount("7.77", .egp))
    }

    @Test(arguments: Currency.allCases.filter { $0 != DemoExchangeRates.base })
    func everyCurrencyHasADemoRate(currency: Currency) {
        #expect(DemoExchangeRates.toBase.contains { $0.from == currency && $0.rate > 0 })
    }
}
