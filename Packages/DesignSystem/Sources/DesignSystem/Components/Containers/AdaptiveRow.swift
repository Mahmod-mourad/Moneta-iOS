import SwiftUI

/// A name and its value. At accessibility text sizes the value goes under the name, so that an amount is not
/// broken in the middle.
public struct AdaptiveRow<Name: View, Value: View>: View {
    private let name: Name
    private let value: Value
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(@ViewBuilder name: () -> Name, @ViewBuilder value: () -> Value) {
        self.name = name()
        self.value = value()
    }

    public var body: some View {
        let isLarge = typeSize.isAccessibilitySize
        let layout = isLarge
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: DSSpacing.sm))
        layout {
            name
            if !isLarge { Spacer(minLength: DSSpacing.sm) }
            value.multilineTextAlignment(isLarge ? .leading : .trailing)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
