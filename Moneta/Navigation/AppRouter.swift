import Budgets
import Observation
import SwiftUI

/// Owns which tab is selected and each tab's navigation stack.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    private var paths: [AppTab: [Route]] = [:]

    func path(for tab: AppTab) -> Binding<[Route]> {
        Binding(
            get: { self.paths[tab] ?? [] },
            set: { self.paths[tab] = $0 }
        )
    }

    /// Back to the start, for the next person who signs in.
    func reset() {
        selectedTab = .home
        paths = [:]
    }

    /// Shows a budget from a notification or a link. The list is under it, so Back goes somewhere.
    func open(_ link: BudgetLink) {
        selectedTab = .home
        switch link {
        case .list: paths[.home] = [.budgets]
        case let .budget(category): paths[.home] = [.budgets, .budget(category)]
        }
    }

    /// Asks the person to check and save a note that they gave to a shortcut.
    func addNoteToNewest(_ note: String) {
        paths[.transactions] = [.noteOnNewest(note)]
        selectedTab = .transactions
    }

    /// The first screen of a tab.
    func showRoot(of tab: AppTab) {
        paths[tab] = []
        selectedTab = tab
    }

    func push(_ route: Route, on tab: AppTab) {
        paths[tab, default: []].append(route)
    }
}
