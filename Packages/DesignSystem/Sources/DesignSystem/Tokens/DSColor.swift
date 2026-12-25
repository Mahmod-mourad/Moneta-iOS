import SwiftUI

/// Colours by role. Use these in every view; never a hex value or a system colour.
public enum DSColor {
    public static let background = Palette.background.color
    public static let surface = Palette.surface.color
    public static let border = Palette.border.color
    public static let textPrimary = Palette.textPrimary.color
    public static let textSecondary = Palette.textSecondary.color
    public static let accent = Palette.accent.color
    public static let onAccent = Palette.onAccent.color
    /// An error, or something that cannot be undone. Not for an ordinary expense.
    public static let danger = Palette.danger.color
    /// Something to look at soon.
    public static let warning = Palette.warning.color
    public static let success = Palette.success.color
}
