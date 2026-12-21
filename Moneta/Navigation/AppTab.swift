import Core
import Foundation
import SwiftUI

/// The four root tabs.
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case transactions
    case transfer
    case settings

    var id: String { rawValue }

    /// The title as a plain string in the chosen language. The navigation bar is UIKit and
    /// does not re-resolve a `Text` when the in-app locale changes, so it gets a `String`.
    func title(locale: Locale, bundle: Bundle = .main) -> String {
        let strings = bundle.localizedBundle(for: locale)
        switch self {
        case .home: return String(localized: "tab.home", bundle: strings)
        case .transactions: return String(localized: "tab.transactions", bundle: strings)
        case .transfer: return String(localized: "tab.transfer", bundle: strings)
        case .settings: return String(localized: "tab.settings", bundle: strings)
        }
    }

    var title: Text {
        switch self {
        case .home: Text("tab.home")
        case .transactions: Text("tab.transactions")
        case .transfer: Text("tab.transfer")
        case .settings: Text("tab.settings")
        }
    }

    var systemImage: String {
        switch self {
        case .home: "house"
        case .transactions: "list.bullet.rectangle"
        case .transfer: "arrow.left.arrow.right"
        case .settings: "gearshape"
        }
    }
}
