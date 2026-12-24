import SwiftUI
import UIKit

/// One colour with a light and a dark value, and optionally stronger ones for Increase Contrast. Resolved by
/// the system, so it follows both settings without any view code.
struct ColorToken: Sendable {
    struct Pair: Sendable {
        let light: RGB
        let dark: RGB
    }

    let light: RGB
    let dark: RGB
    /// Used when Increase Contrast is on. The same as the normal pair unless one is given.
    let increased: Pair

    init(light: UInt32, dark: UInt32, increased: (light: UInt32, dark: UInt32)? = nil) {
        self.light = RGB(hex: light)
        self.dark = RGB(hex: dark)
        self.increased = Pair(light: RGB(hex: increased?.light ?? light), dark: RGB(hex: increased?.dark ?? dark))
    }

    var color: Color {
        let normal = Pair(light: light, dark: dark)
        let increased = increased
        return Color(uiColor: UIColor { traits in
            let pair = traits.accessibilityContrast == .high ? increased : normal
            let rgb = traits.userInterfaceStyle == .dark ? pair.dark : pair.light
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }
}
