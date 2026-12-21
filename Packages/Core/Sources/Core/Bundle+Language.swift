import Foundation

public extension Bundle {
    /// The sub-bundle that holds the strings for `locale`'s language, or `self` when the
    /// bundle has no translation for it. Needed for text that does not follow the SwiftUI
    /// environment locale: navigation titles, system prompts and announcements.
    func localizedBundle(for locale: Locale) -> Bundle {
        guard let code = locale.language.languageCode?.identifier,
              let path = path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return self }
        return bundle
    }
}
