import Foundation

/// The languages a person can choose in the app. Pure rules, no UI framework.
enum AppLanguage: String, CaseIterable, Sendable {
    case system
    case english = "en"
    case arabic = "ar"
    case german = "de"

    /// The locale the app should use for text, numbers and dates.
    var locale: Locale {
        switch self {
        case .system: .autoupdatingCurrent
        case .english, .arabic, .german: Locale(identifier: rawValue)
        }
    }

    /// True when the chosen language is written right to left.
    var isRightToLeft: Bool {
        locale.language.characterDirection == .rightToLeft
    }
}
