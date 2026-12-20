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
    public static let danger = Palette.danger.color
    public static let success = Palette.success.color
}
