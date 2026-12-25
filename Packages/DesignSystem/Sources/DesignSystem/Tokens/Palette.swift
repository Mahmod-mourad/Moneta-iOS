import Foundation

/// The raw colour values. Internal on purpose: features use `DSColor` (roles), never
/// these, so a rebrand touches this one file.
enum Palette {
    static let background = ColorToken(light: 0xF2F3F7, dark: 0x0B0D12)
    static let surface = ColorToken(light: 0xFFFFFF, dark: 0x161A22)
    static let border = ColorToken(light: 0xD0D5DD, dark: 0x344054, increased: (0x667085, 0x98A2B3))
    static let textPrimary = ColorToken(light: 0x111827, dark: 0xF3F4F6)
    static let textSecondary = ColorToken(
        light: 0x4B5563, dark: 0x9CA3AF, increased: (0x374151, 0xD1D5DB)
    )
    static let accent = ColorToken(light: 0x0A58CA, dark: 0x6EA8FF)
    static let onAccent = ColorToken(light: 0xFFFFFF, dark: 0x0B0D12)
    static let danger = ColorToken(light: 0xB42318, dark: 0xFDA29B)
    static let warning = ColorToken(light: 0x93480A, dark: 0xFEC84B)
    static let success = ColorToken(light: 0x067647, dark: 0x75E0A7)
}
