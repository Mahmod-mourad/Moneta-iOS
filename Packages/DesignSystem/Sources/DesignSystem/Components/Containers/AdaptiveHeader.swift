import SwiftUI

/// The heading of a group of cards, with something to do next to it. At accessibility text sizes that goes under it.
public struct AdaptiveHeader<Action: View>: View {
    private let title: Text
    private let action: Action
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(title: Text, @ViewBuilder action: () -> Action = { EmptyView() }) {
        self.title = title
        self.action = action()
    }

    public var body: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.xs))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline))
        layout {
            title
                .font(DSFont.title)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            if !typeSize.isAccessibilitySize { Spacer(minLength: DSSpacing.sm) }
            action
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.top, DSSpacing.sm)
    }
}
