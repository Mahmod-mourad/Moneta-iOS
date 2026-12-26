import SwiftUI

/// A row in a ``DSCard`` that leads to another screen, with what is worth knowing before it is opened.
///
/// At accessibility text sizes the symbol and the arrow go, and the words and the amount get the whole width.
public struct DSLinkRow<Value: View>: View {
    private let title: Text
    private let detail: Text?
    private let systemImage: String
    private let action: () -> Void
    private let value: Value
    @ScaledMetric private var iconWidth = 28
    @Environment(\.dynamicTypeSize) private var typeSize

    public init(
        _ title: Text, detail: Text? = nil, systemImage: String, action: @escaping () -> Void,
        @ViewBuilder value: () -> Value = { EmptyView() }
    ) {
        self.title = title
        self.detail = detail
        self.systemImage = systemImage
        self.action = action
        self.value = value()
    }

    public var body: some View {
        Button(action: action) {
            HStack(spacing: DSSpacing.sm) {
                if !typeSize.isAccessibilitySize {
                    Image(systemName: systemImage)
                        .frame(width: iconWidth)
                        .foregroundStyle(DSColor.accent)
                        .accessibilityHidden(true)
                }
                AdaptiveRow { name } value: { value }
                if !typeSize.isAccessibilitySize {
                    Image(systemName: "chevron.forward")
                        .font(DSFont.caption)
                        .foregroundStyle(DSColor.textSecondary)
                        .accessibilityHidden(true)
                }
            }
            .padding(.vertical, DSSpacing.sm)
            .frame(minHeight: DSTarget.minimum)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var name: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            title.font(DSFont.body).foregroundStyle(DSColor.textPrimary)
            if let detail { detail.font(DSFont.caption).foregroundStyle(DSColor.textSecondary) }
        }
        .multilineTextAlignment(.leading)
        // Longer words go on another line. Without this the row cuts them off.
        .fixedSize(horizontal: false, vertical: true)
    }
}
