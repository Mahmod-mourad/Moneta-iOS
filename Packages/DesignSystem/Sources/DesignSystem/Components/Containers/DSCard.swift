import SwiftUI

/// A rounded surface that groups related content, like the groups of a system list. It has an edge only with
/// Increase Contrast.
public struct DSCard<Content: View>: View {
    private let content: Content
    private let verticalPadding: CGFloat
    @Environment(\.colorSchemeContrast) private var contrast

    /// - Parameter ofRows: For rows such as ``DSLinkRow``, which have space above and below them already.
    public init(ofRows: Bool = false, @ViewBuilder content: () -> Content) {
        verticalPadding = ofRows ? DSSpacing.xs : DSSpacing.md
        self.content = content()
    }

    public var body: some View {
        content
            .padding(.horizontal, DSSpacing.md)
            .padding(.vertical, verticalPadding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(DSColor.surface, in: shape)
            .overlay { if contrast == .increased { shape.stroke(DSColor.border, lineWidth: 1) } }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DSRadius.lg)
    }
}
