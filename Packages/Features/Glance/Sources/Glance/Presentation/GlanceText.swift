import Core
import Foundation
import SwiftUI

/// Text in the language chosen in the app. A widget runs without the app and would take the phone's.
struct GlanceText: Sendable {
    let locale: Locale

    /// - Parameter language: Nil when nothing was saved. Then the phone's language is the best guess.
    init(_ language: String?) { locale = language.map(Locale.init(identifier:)) ?? .current }

    func callAsFunction(_ key: String, _ arguments: String...) -> String {
        let format = Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
        return arguments.isEmpty ? format : String(format: format, arguments: arguments)
    }

    func percent(_ value: Int) -> String { (Double(value) / 100).formatted(.percent.locale(locale)) }

    func day(_ date: Date) -> String {
        date.formatted(Date.FormatStyle(locale: locale).day().month(.abbreviated).hour().minute())
    }

    var layoutDirection: LayoutDirection {
        locale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }
}
