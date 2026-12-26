import SwiftUI

/// Type scale. Every style is built on a system text style, so Dynamic Type works
/// without extra code.
public enum DSFont {
    public static let largeTitle = Font.largeTitle.weight(.bold)
    public static let title = Font.title2.weight(.semibold)
    public static let headline = Font.headline
    public static let body = Font.body
    public static let caption = Font.caption
    /// The one sum that a screen is about.
    public static let total = Font.largeTitle.weight(.bold).monospacedDigit()
    /// Money. Monospaced digits so amounts line up in a list.
    public static let amount = Font.title3.weight(.semibold).monospacedDigit()
}
