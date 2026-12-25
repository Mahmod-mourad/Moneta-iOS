import Testing
@testable import DesignSystem

/// WCAG AA asks for 4.5:1 for normal text. These pairs are the ones the components
/// actually draw, checked in both appearances.
struct ContrastTests {
    private struct Pair: CustomTestStringConvertible, Sendable {
        let name: String
        let text: ColorToken
        let background: ColorToken
        var testDescription: String { name }
    }

    private static let pairs: [Pair] = [
        Pair(name: "textPrimary on background", text: Palette.textPrimary, background: Palette.background),
        Pair(name: "textPrimary on surface", text: Palette.textPrimary, background: Palette.surface),
        Pair(name: "textSecondary on background", text: Palette.textSecondary, background: Palette.background),
        Pair(name: "textSecondary on surface", text: Palette.textSecondary, background: Palette.surface),
        Pair(name: "onAccent on accent", text: Palette.onAccent, background: Palette.accent),
        Pair(name: "onAccent on danger", text: Palette.onAccent, background: Palette.danger),
        Pair(name: "accent on background", text: Palette.accent, background: Palette.background),
        Pair(name: "accent on surface", text: Palette.accent, background: Palette.surface),
        Pair(name: "danger on background", text: Palette.danger, background: Palette.background),
        Pair(name: "danger on surface", text: Palette.danger, background: Palette.surface),
        Pair(name: "warning on background", text: Palette.warning, background: Palette.background),
        Pair(name: "warning on surface", text: Palette.warning, background: Palette.surface),
        Pair(name: "success on background", text: Palette.success, background: Palette.background),
        Pair(name: "success on surface", text: Palette.success, background: Palette.surface)
    ]

    @Test(arguments: pairs)
    private func lightMeetsAA(pair: Pair) {
        #expect(pair.text.light.contrastRatio(with: pair.background.light) >= 4.5)
    }

    @Test(arguments: pairs)
    private func darkMeetsAA(pair: Pair) {
        #expect(pair.text.dark.contrastRatio(with: pair.background.dark) >= 4.5)
    }

    /// With Increase Contrast on, the edge of a field or a card must be visible too: WCAG asks for 3:1.
    @Test func withIncreasedContrastBordersCanBeSeen() {
        for background in [Palette.background, Palette.surface] {
            #expect(Palette.border.increased.light.contrastRatio(with: background.light) >= 3)
            #expect(Palette.border.increased.dark.contrastRatio(with: background.dark) >= 3)
        }
    }

    /// 7:1 is the stricter level, AAA.
    @Test func withIncreasedContrastSecondaryTextIsStronger() {
        for background in [Palette.background, Palette.surface] {
            #expect(Palette.textSecondary.increased.light.contrastRatio(with: background.light) >= 7)
            #expect(Palette.textSecondary.increased.dark.contrastRatio(with: background.dark) >= 7)
        }
    }

    @Test func blackOnWhiteIsTwentyOne() {
        let ratio = RGB(hex: 0x000000).contrastRatio(with: RGB(hex: 0xFFFFFF))
        #expect(abs(ratio - 21) < 0.01)
    }
}
