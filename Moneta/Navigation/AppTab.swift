import SwiftUI

/// The four root tabs.
enum AppTab: String, CaseIterable, Identifiable {
    case home
    case transactions
    case transfer
    case settings

    var id: String { rawValue }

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
