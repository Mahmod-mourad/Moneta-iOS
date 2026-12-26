import Core
import Foundation
import Synchronization
@testable import Budgets

final class FakeBudgets: BudgetsRepository {
    struct Broken: Error {}
    private struct State {
        var budgets: [SavedBudget]
        var isBroken = false
        var isUnread = false
    }

    private let state: Mutex<State>

    init(_ budgets: [Budget] = []) {
        state = Mutex(State(budgets: budgets.map { SavedBudget(budget: $0, state: .synced) }))
    }

    func setBroken(_ isBroken: Bool) { state.withLock { $0.isBroken = isBroken } }

    /// The bank was never reached.
    func setUnread(_ isUnread: Bool) { state.withLock { $0.isUnread = isUnread } }

    func missesUnreadable() async throws -> Bool { false }

    func readForTheFirstTime() async throws {
        if state.withLock({ $0.isUnread }) { throw AppError.offline }
    }

    func put(_ saved: SavedBudget) {
        state.withLock { state in
            state.budgets.removeAll { $0.budget.id == saved.budget.id }
            state.budgets.append(saved)
        }
    }

    func all() async throws -> [SavedBudget] {
        try state.withLock { state in
            if state.isBroken { throw Broken() }
            return state.budgets.sorted { $0.budget.category < $1.budget.category }
        }
    }

    func set(_ budget: Budget?, for category: String) async throws {
        try state.withLock { state in
            if state.isBroken { throw Broken() }
            state.budgets.removeAll { $0.budget.category == category }
            if let budget { state.budgets.append(SavedBudget(budget: budget, state: .pending)) }
        }
    }

    func dropUnsent(for category: String) async throws {
        state.withLock { $0.budgets.removeAll { $0.budget.category == category && $0.state != .synced } }
    }
}

/// What the app hands over about spending. Counts how often it is asked.
final class FakeSpending: Sendable {
    private struct State {
        var history = SpendingHistory(entries: [], isComplete: true, isStale: false)
        var isBroken = false
        var reads = 0
        var isHeld = false
    }

    private let state = Mutex(State())
    var reads: Int { state.withLock { $0.reads } }

    func set(_ entries: [BudgetEntry], isComplete: Bool = true, isStale: Bool = false) {
        state.withLock { $0.history = SpendingHistory(entries: entries, isComplete: isComplete, isStale: isStale) }
    }

    func setBroken(_ isBroken: Bool) { state.withLock { $0.isBroken = isBroken } }

    func hold(_ isHeld: Bool) { state.withLock { $0.isHeld = isHeld } }

    /// A held read goes on after a cancellation, like an answer that is already on its way.
    var source: SpendingSource {
        { [self] _ in
            state.withLock { $0.reads += 1 }
            while state.withLock({ $0.isHeld }) { await Task.yield() }
            return try state.withLock { state in
                if state.isBroken { throw AppError.offline }
                return state.history
            }
        }
    }
}

/// The phone's notifications without the phone.
final class FakeAlertCenter: AlertCenter {
    struct Posted: Equatable { let id: String, date: Date? }
    private struct State {
        var permission = AlertPermission.allowed
        var answer = AlertPermission.allowed
        var questions = 0
        var isBroken = false
        /// Every one that was given, also those that are gone.
        var posted: [Posted] = []
        var visible: Set<String> = []
        var moves = 0
        var waiting: [String: Date] = [:]
        /// The one that the system will not take.
        var refused: String?
        var whenPosted: @Sendable () -> Void = {}
    }

    private let state = Mutex(State())
    var posted: [Posted] { state.withLock { $0.posted } }
    var visible: Set<String> { state.withLock { $0.visible } }
    var moves: Int { state.withLock { $0.moves } }
    var questions: Int { state.withLock { $0.questions } }

    func refuse(_ id: String?) { state.withLock { $0.refused = id } }
    func whenPosted(_ action: @escaping @Sendable () -> Void) { state.withLock { $0.whenPosted = action } }
    /// The end of the quiet hours came.
    func deliver() { state.withLock { $0.waiting = [:] } }

    func set(_ permission: AlertPermission, answer: AlertPermission = .allowed) {
        state.withLock { ($0.permission, $0.answer) = (permission, answer) }
    }

    func permission() async -> AlertPermission { state.withLock { $0.permission } }

    func askForPermission() async -> AlertPermission {
        state.withLock { state in
            if state.permission == .notAsked {
                state.permission = state.answer
                state.questions += 1
            }
            return state.permission
        }
    }

    func post(_ message: AlertMessage, at date: Date?) async throws {
        try state.withLock { state in
            if state.refused == message.id { throw AppError.unknown }
            state.posted.append(Posted(id: message.id, date: date))
            state.visible.insert(message.id)
            state.waiting[message.id] = date
        }
        state.withLock { $0.whenPosted }()
    }

    func remove(_ ids: [String]) async {
        state.withLock { state in
            state.visible.subtract(ids)
            for id in ids { state.waiting[id] = nil }
        }
    }

    func move(_ id: String, to date: Date) async throws {
        try state.withLock { state in
            if state.refused == id { throw AppError.unknown }
            guard state.waiting[id] != nil else { return }
            state.waiting[id] = date
            state.moves += 1
        }
        state.withLock { $0.whenPosted }()
    }

    func waiting() async -> [String: Date] { state.withLock { $0.waiting } }
    func removeAll() { state.withLock { ($0.visible, $0.waiting) = ([], [:]) } }
}
