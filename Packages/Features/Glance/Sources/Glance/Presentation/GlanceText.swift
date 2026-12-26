import Core
import Foundation
import SwiftUI

/// Text in the language chosen in the app. A widget runs without the app and would take the phone's.
struct GlanceText: Sendable {
    let locale: Locale

    /// - Parameter language: Nil when nothing was saved. Then the phone's language is the best guess.
    init(_ language: String?) { locale = language.map(Locale.init(identifier:)) ?? .current }

    init(_ locale: Locale) { self.locale = locale }

    func callAsFunction(_ key: String, _ arguments: String...) -> String {
        let format = Bundle.module.localizedBundle(for: locale).localizedString(forKey: key, value: nil, table: nil)
        return arguments.isEmpty ? format : String(format: format, arguments: arguments)
    }

    func percent(_ value: Int) -> String { (Double(value) / 100).formatted(.percent.locale(locale)) }

    /// - Parameter isShort: Without the time.
    func day(_ date: Date, isShort: Bool = false) -> String {
        let day = Date.FormatStyle(locale: locale).day().month(.abbreviated)
        return date.formatted(isShort ? day : day.hour().minute())
    }

    var layoutDirection: LayoutDirection {
        locale.language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }
}
