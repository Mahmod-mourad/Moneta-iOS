import SwiftUI

/// The combinations every component preview must cover: language and direction,
/// light and dark, and large text. Features reuse it for their own previews.
public enum DSPreviewVariant: CaseIterable, Sendable {
    case englishLight
    case arabicDark
    case arabicLight
    case englishLargeText

    var locale: Locale {
        switch self {
        case .arabicDark, .arabicLight: Locale(identifier: "ar")
        default: Locale(identifier: "en")
        }
    }

    var layoutDirection: LayoutDirection {
        locale.language.languageCode?.identifier == "ar" ? .rightToLeft : .leftToRight
    }

    var colorScheme: ColorScheme {
        self == .arabicDark ? .dark : .light
    }

    var dynamicTypeSize: DynamicTypeSize {
        self == .englishLargeText ? .accessibility3 : .large
    }
}

extension View {
    /// Wraps a preview in the environment of one variant, on the app background.
    public func dsPreview(_ variant: DSPreviewVariant) -> some View {
        padding(DSSpacing.md)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(DSColor.background)
            .environment(\.locale, variant.locale)
            .environment(\.layoutDirection, variant.layoutDirection)
            .dynamicTypeSize(variant.dynamicTypeSize)
            .preferredColorScheme(variant.colorScheme)
    }
}
