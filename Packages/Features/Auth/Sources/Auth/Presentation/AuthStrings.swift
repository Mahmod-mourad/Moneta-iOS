import Core
import Foundation

/// The feature's strings as plain text, for what SwiftUI does not translate by itself: the Face ID
/// prompt and VoiceOver announcements. It follows the in-app language, not the device's.
enum AuthStrings {
    static func string(_ key: String, locale: Locale) -> String {
        Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
    }
}
