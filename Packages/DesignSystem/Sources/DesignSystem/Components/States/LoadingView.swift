import SwiftUI

/// Shown while content loads. Announces itself to VoiceOver as one element.
public struct LoadingView: View {
    private let message: Text?

    public init(message: Text? = nil) {
        self.message = message
    }

    public var body: some View {
        VStack(spacing: DSSpacing.md) {
            ProgressView()
            (message ?? Text("ds.loading.default", bundle: .module))
                .font(DSFont.body)
                .foregroundStyle(DSColor.textSecondary)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
    }
}
