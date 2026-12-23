import DesignSystem
import SwiftUI

/// A name and its amount. At accessibility text sizes the amount goes under the name, not beside it.
struct AdaptiveRow<Name: View, Amount: View>: View {
    @ViewBuilder let name: Name
    @ViewBuilder let amount: Amount
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: DSSpacing.sm))
        layout {
            name
            if !typeSize.isAccessibilitySize { Spacer(minLength: DSSpacing.sm) }
            amount
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
