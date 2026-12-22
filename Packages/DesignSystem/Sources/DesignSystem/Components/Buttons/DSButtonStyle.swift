import SwiftUI

public enum DSButtonKind: Sendable {
    case primary
    case secondary
}

/// Primary and secondary button. Shows a spinner and ignores taps while loading.
/// Callers should also apply `.disabled(isLoading)` so VoiceOver cannot activate it.
public struct DSButtonStyle: ButtonStyle {
    private let kind: DSButtonKind
    private let isLoading: Bool
    @Environment(\.isEnabled) private var isEnabled

    public init(kind: DSButtonKind, isLoading: Bool = false) {
        self.kind = kind
        self.isLoading = isLoading
    }

    public func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: DSSpacing.sm) {
            if isLoading {
                ProgressView().accessibilityLabel(Text("ds.loading.default", bundle: .module))
            }
            configuration.label
        }
        .font(DSFont.headline)
        // A label that wraps at a large text size stays centered instead of hugging one edge.
        .multilineTextAlignment(.center)
        .foregroundStyle(kind == .primary ? DSColor.onAccent : DSColor.accent)
        // Padding comes before the minimum height, so a one-line button stays 44 pt tall and a
        // wrapped label still has room above and below.
        .padding(.vertical, DSSpacing.sm)
        .frame(maxWidth: .infinity, minHeight: DSTarget.minimum)
        .padding(.horizontal, DSSpacing.md)
        .background(kind == .primary ? DSColor.accent : Color.clear, in: shape)
        .overlay { if kind == .secondary { shape.stroke(DSColor.accent, lineWidth: 1.5) } }
        .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.5)
        .allowsHitTesting(!isLoading)
        .accessibilityAddTraits(isLoading ? .updatesFrequently : [])
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DSRadius.md)
    }
}

extension ButtonStyle where Self == DSButtonStyle {
    public static func ds(_ kind: DSButtonKind, isLoading: Bool = false) -> DSButtonStyle {
        DSButtonStyle(kind: kind, isLoading: isLoading)
    }
}
