import Core
import Foundation

/// A limit for the amount, as the person types it.
enum TypedLimit: Equatable {
    case empty
    case amount(Decimal)
    /// Not an amount, or one that can be read in two ways: "1,234" is a thousand in one country and 1.234 in another.
    case unreadable

    init(_ text: String) {
        var plain = AmountText.normalized(text)
        guard !plain.isEmpty else { self = .empty; return }
        // "12." comes before "12.50", and ".5" is half a unit.
        if plain.hasPrefix(".") { plain = "0" + plain }
        if plain.hasSuffix(".") { plain.removeLast() }
        // Any currency will do: a limit is only compared inside one account, and every currency has two decimals.
        guard let money = Money(decimalString: plain, currency: .eur), !money.isNegative else {
            self = .unreadable
            return
        }
        self = .amount(money.amount)
    }

    var value: Decimal? {
        if case let .amount(value) = self { value } else { nil }
    }
}
