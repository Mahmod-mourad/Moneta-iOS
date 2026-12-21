import Core
import Foundation

/// Fixed demo rates. They are not market rates and the screen says so.
enum DemoExchangeRates {
    static let base = Currency.eur

    /// Built from integers: a literal such as 0.92 would pass through `Double` first.
    static let toBase: [ExchangeRate] = [
        rate(.usd, tenThousandths: 9200),
        rate(.aed, tenThousandths: 2500),
        rate(.sar, tenThousandths: 2450),
        rate(.egp, tenThousandths: 185)
    ]

    private static func rate(_ currency: Currency, tenThousandths: Int) -> ExchangeRate {
        ExchangeRate(from: currency, to: base, rate: Decimal(tenThousandths) / 10_000)
    }
}

enum PortfolioTotal {
    /// Converts each balance at full precision, adds, and rounds once at the end.
    /// Nil when a currency has no rate: no total is better than a wrong one.
    static func of(_ accounts: [Account], in base: Currency, rates: [ExchangeRate]) -> Money? {
        let converted = accounts.map { account -> Money? in
            let balance = account.balance
            if balance.currency == base { return balance }
            return rates.first { $0.from == balance.currency && $0.to == base }
                .flatMap { balance.converted(using: $0) }
        }
        let amounts = converted.compactMap { $0 }
        guard amounts.count == converted.count else { return nil }
        return Money.sum(amounts, in: base)?.rounded()
    }
}
