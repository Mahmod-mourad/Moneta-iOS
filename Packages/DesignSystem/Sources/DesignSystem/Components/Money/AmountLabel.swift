import Core
import SwiftUI

/// Shows a `Money` value formatted for the current locale (so it follows the in-app
/// language), with monospaced digits.
public struct AmountLabel: View {
    private let money: Money
    @Environment(\.locale) private var locale

    public init(_ money: Money) {
        self.money = money
    }

    public var body: some View {
        Text(money.formatted(locale: locale))
            .font(DSFont.amount)
            .foregroundStyle(money.isNegative ? DSColor.danger : DSColor.textPrimary)
            .environment(\.layoutDirection, .leftToRight)
            .accessibilityLabel(Text(money.formatted(locale: locale)))
    }
}
