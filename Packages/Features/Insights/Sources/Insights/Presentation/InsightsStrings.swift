import Core
import SwiftUI

enum InsightsStrings {
    /// A string in the language chosen in the app, which can differ from the phone's.
    static func string(_ key: String.LocalizationValue, locale: Locale) -> String {
        let bundle = Bundle.module
        let code = locale.language.languageCode?.identifier ?? "en"
        let localized = bundle.path(forResource: code, ofType: "lproj").flatMap(Bundle.init(path:))
        return String(localized: key, bundle: localized ?? bundle)
    }

    static func categoryKey(_ name: String) -> LocalizedStringKey {
        LocalizedStringKey("category." + name.lowercased())
    }

    static func statusKey(_ status: ModelStatus) -> LocalizedStringKey? {
        switch status {
        case .available: nil
        case .deviceNotEligible: "insights.model.notEligible"
        case .turnedOff: "insights.model.turnedOff"
        case .notReady: "insights.model.notReady"
        case .languageUnsupported: "insights.model.language"
        }
    }

    static func aggregateKey(_ aggregate: SpendingAggregate) -> LocalizedStringKey {
        switch aggregate {
        case .total: "insights.aggregate.total"
        case .count: "insights.aggregate.count"
        case .average: "insights.aggregate.average"
        case .largest: "insights.aggregate.largest"
        }
    }
}
