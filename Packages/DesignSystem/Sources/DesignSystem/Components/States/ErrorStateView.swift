import SwiftUI

/// Shown when loading failed. Always offers a retry.
public struct ErrorStateView: View {
    private let title: Text
    private let message: Text
    private let onRetry: () -> Void

    public init(title: Text, message: Text, onRetry: @escaping () -> Void) {
        self.title = title
        self.message = message
        self.onRetry = onRetry
    }

    public var body: some View {
        StateLayout {
            VStack(spacing: DSSpacing.md) {
                Image(systemName: "exclamationmark.triangle")
                    .font(.largeTitle)
                    .foregroundStyle(DSColor.danger)
                    .accessibilityHidden(true)
                title
                    .font(DSFont.title)
                    .foregroundStyle(DSColor.textPrimary)
                    .multilineTextAlignment(.center)
                message
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
                    .multilineTextAlignment(.center)
                Button(action: onRetry) { Text("ds.error.retry", bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .padding(.top, DSSpacing.sm)
            }
        }
    }
}
