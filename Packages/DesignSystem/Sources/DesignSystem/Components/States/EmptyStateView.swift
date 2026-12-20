import SwiftUI

/// Shown when there is nothing to list yet. Can offer one action.
public struct EmptyStateView: View {
    private let systemImage: String
    private let title: Text
    private let message: Text
    private let action: DSAction?

    public init(systemImage: String, title: Text, message: Text, action: DSAction? = nil) {
        self.systemImage = systemImage
        self.title = title
        self.message = message
        self.action = action
    }

    public var body: some View {
        StateLayout {
            VStack(spacing: DSSpacing.md) {
                Image(systemName: systemImage)
                    .font(.largeTitle)
                    .foregroundStyle(DSColor.textSecondary)
                    .accessibilityHidden(true)
                title
                    .font(DSFont.title)
                    .foregroundStyle(DSColor.textPrimary)
                    .multilineTextAlignment(.center)
                message
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
                    .multilineTextAlignment(.center)
                if let action {
                    Button(action: action.handler) { action.title }
                        .buttonStyle(.ds(.primary))
                        .padding(.top, DSSpacing.sm)
                }
            }
        }
    }
}
