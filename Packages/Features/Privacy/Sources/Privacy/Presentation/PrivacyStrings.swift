import Core
import Foundation

/// Text for what SwiftUI does not translate by itself: the PDF and VoiceOver announcements.
enum PrivacyStrings {
    static func string(_ key: String, locale: Locale) -> String {
        Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
    }

    /// What VoiceOver says when the state changes: also what is wrong with an export that is ready.
    static func announcement(_ state: ExportViewModel.State, locale: Locale) -> String? {
        let keys: [String?] = switch state {
        case .idle, .preparing: []
        case .failed: ["privacy.export.failed"]
        case let .ready(result):
            [
                "privacy.export.ready", result.isComplete ? nil : "privacy.export.incomplete",
                result.isStale ? "privacy.export.stale" : nil
            ]
        }
        let texts = keys.compactMap(\.self).map { string($0, locale: locale) }
        return texts.isEmpty ? nil : texts.joined(separator: ". ")
    }
}
