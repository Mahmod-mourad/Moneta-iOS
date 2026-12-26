import Core
import SwiftUI

enum InsightsStrings {
    /// A string in the language chosen in the app, which can differ from the phone's.
    static func string(_ key: String, locale: Locale) -> String {
        String(localized: String.LocalizationValue(key), bundle: Bundle.module.localizedBundle(for: locale))
    }

    static func text(_ key: String) -> Text {
        Text(LocalizedStringKey(key), bundle: .module)
    }

    /// Nil for a category this app has no name for. The server's word is shown then.
    private static func categoryKey(_ name: String) -> String? {
        Categories.all.contains(name) ? "category." + name.lowercased() : nil
    }

    static func category(_ name: String) -> Text {
        categoryKey(name).map(text) ?? Text(verbatim: name)
    }

    static func categoryName(_ name: String, locale: Locale) -> String {
        categoryKey(name).map { string($0, locale: locale) } ?? name
    }

    static func statusKey(_ status: ModelStatus) -> String? {
        switch status {
        case .available: nil
        case .deviceNotEligible: "insights.model.notEligible"
        case .turnedOff: "insights.model.turnedOff"
        case .notReady: "insights.model.notReady"
        case .languageUnsupported: "insights.model.language"
        case .switchedOff: "insights.model.switchedOff"
        case .tookTooLong: "insights.model.tookTooLong"
        }
    }

    static func aggregateKey(_ aggregate: SpendingAggregate) -> String {
        switch aggregate {
        case .total: "insights.aggregate.total"
        case .count: "insights.aggregate.count"
        case .average: "insights.aggregate.average"
        case .largest: "insights.aggregate.largest"
        }
    }

    /// The figures as they are shown. A count has no currency, so it is one number.
    static func figures(_ answer: SpendingAnswer, locale: Locale) -> [String] {
        guard answer.query.aggregate == .count else {
            return answer.figures.map { $0.amount.formatted(locale: locale) }
        }
        let count = answer.figures.reduce(0) { $0 + $1.rows.count }
        return count == 0 ? [] : [count.formatted(.number.locale(locale))]
    }

    /// What VoiceOver says when the state changes. Nil when there is nothing to say.
    static func announcement(_ state: AskViewModel.State, locale: Locale) -> String? {
        let keys: [String]
        switch state {
        case .idle: return nil
        case .loading: keys = ["insights.loading"]
        case .failed: keys = ["insights.failed"]
        case .done(.incomplete): keys = ["insights.incomplete"]
        case .done(.unclear(.tookTooLong)): keys = ["insights.model.tookTooLong"]
        case let .done(.unclear(status)): keys = ["insights.unclear", statusKey(status)].compactMap(\.self)
        case let .done(.answer(answer)): return announcement(answer, locale: locale)
        }
        return keys.map { string($0, locale: locale) }.joined(separator: " ")
    }

    private static func announcement(_ answer: SpendingAnswer, locale: Locale) -> String {
        let figures = figures(answer, locale: locale)
        let result = figures.isEmpty
            ? string("insights.nothing", locale: locale)
            : string(aggregateKey(answer.query.aggregate), locale: locale) + ": "
                + figures.formatted(.list(type: .and).locale(locale))
        return answer.isStale ? result + ". " + string("insights.stale", locale: locale) : result
    }
}
