import Core
import SwiftUI

/// Shows a `Money` value formatted for the current locale (so it follows the in-app
/// language), with monospaced digits.
public struct AmountLabel: View {
    private let money: Money
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    public init(_ money: Money) {
        self.money = money
    }

    public var body: some View {
        if hidesAmounts {
            // Always as long, and without the colour of the sign, so that nothing about the number shows.
            Text(verbatim: "••••••")
                .font(DSFont.amount)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityLabel(Text("amount.hidden", bundle: .module))
        } else {
            Text(money.formatted(locale: locale))
                .font(DSFont.amount)
                .foregroundStyle(money.isNegative ? DSColor.danger : DSColor.textPrimary)
        }
    }
}

extension EnvironmentValues {
    /// Covers every ``AmountLabel`` below, when the person chose to hide balances.
    @Entry public var hidesAmounts = false
}
