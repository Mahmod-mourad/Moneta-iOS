import SwiftUI

/// A text field with a visible label and an error line. The error uses an icon and
/// text, never colour alone.
public struct DSTextField: View {
    private let title: Text
    private let error: Text?
    @Binding private var text: String

    public init(title: Text, text: Binding<String>, error: Text? = nil) {
        self.title = title
        self._text = text
        self.error = error
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            title
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textSecondary)
            TextField("", text: $text)
                .font(DSFont.body)
                .foregroundStyle(DSColor.textPrimary)
                .frame(minHeight: DSTarget.minimum)
                .padding(.horizontal, DSSpacing.md)
                .background(DSColor.surface, in: shape)
                .overlay(shape.stroke(error == nil ? DSColor.border : DSColor.danger, lineWidth: error == nil ? 1 : 2))
                .accessibilityLabel(title)
                .accessibilityValue(error ?? Text(verbatim: ""))
            if let error {
                Label { error } icon: { Image(systemName: "exclamationmark.circle.fill") }
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.danger)
                    .accessibilityHidden(true)
            }
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: DSRadius.md)
    }
}
