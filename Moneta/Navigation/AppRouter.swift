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

    func push(_ route: Route, on tab: AppTab) {
        paths[tab, default: []].append(route)
    }
}
