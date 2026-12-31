import Budgets
import Observation
import SwiftUI
import Transfers

/// Owns which tab is selected and each tab's navigation stack.
@MainActor
@Observable
final class AppRouter {
    var selectedTab: AppTab = .home
    /// From outside the app: a link, a notification or a shortcut. It waits until no sheet is open, because the sheet may
    /// have something in it that is not saved.
    private(set) var pending: Request?
    private var paths: [AppTab: [Route]] = [:]
    /// The last note from a shortcut that the person saved or did not want. Its screen can still be open.
    private var offeredNote: UUID?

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
        pending = nil
    }

    struct Request: Equatable {
        enum Target: Equatable {
            case home
            case budget(BudgetLink)
            case transfer(TransferLink)
            case note(String)
        }

        /// So that the same thing can be asked for twice.
        let id = UUID()
        let target: Target
    }

    /// The newest request wins.
    func receive(_ target: Request.Target) { pending = Request(target: target) }

    /// Goes where the request says, once nothing is in the way. Runs in a task of the first screen after the sign-in.
    func applyPending(isBusy: () -> Bool) async {
        while pending != nil, isBusy() {
            guard (try? await Task.sleep(for: .milliseconds(300))) != nil else { return }
        }
        guard let request = pending else { return }
        pending = nil
        switch request.target {
        case .home: showRoot(of: .home)
        case let .budget(link): open(link)
        case let .transfer(link): open(link)
        case let .note(text): addNoteToNewest(text, id: request.id)
        }
    }

    /// Shows a budget from a notification or a link. The list is under it, so Back goes somewhere.
    func open(_ link: BudgetLink) {
        selectedTab = .home
        switch link {
        case .list: paths[.home] = [.budgets]
        case let .budget(category): paths[.home] = [.budgets, .budget(category)]
        }
    }

    /// Shows a transfer that a push is about. A transfer that the person is writing stays under it.
    func open(_ link: TransferLink) {
        paths[.transfer] = [.sentTransfer(link)]
        selectedTab = .transfer
    }

    /// Asks the person to check and save a note that they gave to a shortcut.
    func addNoteToNewest(_ note: String, id: UUID = UUID()) {
        paths[.transactions] = [.noteOnNewest(note, id: id)]
        selectedTab = .transactions
    }

    /// After the app lock the screen is built again, and must not ask a second time.
    func wasOffered(_ id: UUID) -> Bool { offeredNote == id }

    func markOffered(_ id: UUID) { offeredNote = id }

    /// The first screen of a tab.
    func showRoot(of tab: AppTab) {
        paths[tab] = []
        selectedTab = tab
    }

    func push(_ route: Route, on tab: AppTab) {
        paths[tab, default: []].append(route)
    }
}
