import Foundation

extension Bundle {
    /// The sub-bundle that holds the strings for `locale`'s language, or `self` when the
    /// app has no translation for it. Needed for UIKit-owned text (navigation titles),
    /// which does not follow the SwiftUI environment locale.
    func localizedBundle(for locale: Locale) -> Bundle {
        guard let code = locale.language.languageCode?.identifier,
              let path = path(forResource: code, ofType: "lproj"),
              let bundle = Bundle(path: path) else { return self }
        return bundle
    }
}
