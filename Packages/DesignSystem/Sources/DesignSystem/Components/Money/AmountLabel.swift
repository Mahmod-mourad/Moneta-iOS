import Core
import SwiftUI

/// Shows a `Money` value formatted for the current locale (so it follows the in-app
/// language), with monospaced digits.
public struct AmountLabel: View {
    public enum Kind: Sendable {
        /// What somebody has. Less than nothing is red.
        case balance
        /// The one balance that a screen is about.
        case total
        /// Money that came or went. Spending is ordinary, so it is not red, and its minus sign says what it is.
        case movement
    }

    private let money: Money
    private let kind: Kind
    @Environment(\.locale) private var locale
    @Environment(\.hidesAmounts) private var hidesAmounts

    public init(_ money: Money, as kind: Kind = .balance) {
        self.money = money
        self.kind = kind
    }

    public var body: some View {
        if hidesAmounts {
            // Always as long, and without the colour of the sign, so that nothing about the number shows.
            Text(verbatim: "••••••")
                .font(font)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityLabel(Text("amount.hidden", bundle: .module))
        } else {
            Text(money.formatted(locale: locale))
                .font(font)
                .foregroundStyle(color)
        }
    }

    private var font: Font { kind == .total ? DSFont.total : DSFont.amount }

    private var color: Color {
        switch kind {
        case .movement: money.amount > 0 ? DSColor.success : DSColor.textPrimary
        case .balance, .total: money.isNegative ? DSColor.danger : DSColor.textPrimary
        }
    }
}

extension EnvironmentValues {
    /// Covers every ``AmountLabel`` below, when the person chose to hide balances.
    @Entry public var hidesAmounts = false
}
