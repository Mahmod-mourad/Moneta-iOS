import Core
import Foundation

/// Text for what SwiftUI does not translate by itself: the PDF and VoiceOver announcements.
enum PrivacyStrings {
    static func string(_ key: String, locale: Locale) -> String {
        Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
    }
}
