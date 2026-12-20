import SwiftUI
import UIKit

/// One colour with a light and a dark value. Resolved by the system, so it follows
/// dark mode without any view code.
struct ColorToken: Sendable {
    let light: RGB
    let dark: RGB

    init(light: UInt32, dark: UInt32) {
        self.light = RGB(hex: light)
        self.dark = RGB(hex: dark)
    }

    var color: Color {
        let light = light
        let dark = dark
        return Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: rgb.red, green: rgb.green, blue: rgb.blue, alpha: 1)
        })
    }
}
