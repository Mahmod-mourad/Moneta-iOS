import SwiftUI

/// A short notice above content that is still usable, for example saved data shown offline.
public struct StatusBanner: View {
    private let systemImage: String
    private let message: Text

    public init(systemImage: String, message: Text) {
        self.systemImage = systemImage
        self.message = message
    }

    public var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: DSSpacing.sm) {
            Image(systemName: systemImage)
                .accessibilityHidden(true)
            message
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .font(DSFont.caption)
        .foregroundStyle(DSColor.textPrimary)
        .padding(DSSpacing.sm)
        .overlay(RoundedRectangle(cornerRadius: DSRadius.md).strokeBorder(DSColor.textSecondary))
        .accessibilityElement(children: .combine)
    }
}
