import Core
import Foundation

/// A budget with whether the server has it.
struct SavedBudget: Equatable, Sendable {
    let budget: Budget
    let state: BudgetSyncState
}

protocol BudgetsRepository: Sendable {
    /// By category, with the changes that are not sent yet.
    func all() async throws -> [SavedBudget]
    /// Whether the bank has a budget that this version of the app does not understand.
    func missesUnreadable() async throws -> Bool
    /// Asks the bank if it never told which budgets there are, and throws if it cannot. Else it does nothing.
    func readForTheFirstTime() async throws
    /// Nil removes it. Returns once the change is saved on the phone.
    func set(_ budget: Budget?, for category: String) async throws
    /// Forgets the changes that were not sent, and shows what the server has.
    func dropUnsent(for category: String) async throws
}

/// The transactions since a date, handed over by the app.
struct SpendingHistory: Sendable {
    let entries: [BudgetEntry]
    let isComplete: Bool
    let isStale: Bool
}

typealias SpendingSource = @Sendable (Date) async throws -> SpendingHistory

enum AlertPermission: Equatable, Sendable {
    case notAsked
    case allowed
    case denied
}

/// The system's notifications, or a stand-in in tests.
protocol AlertCenter: Sendable {
    func permission() async -> AlertPermission
    /// Shows the system's question if it was never answered.
    func askForPermission() async -> AlertPermission
    /// `date` nil shows it now.
    func post(_ message: AlertMessage, at date: Date?) async throws
    /// Also the ones that are already in the notification list.
    func remove(_ ids: [String]) async
    /// The ids of the ones that wait for the end of the quiet hours, and when they come.
    func waiting() async -> [String: Date]
    /// Gives a waiting one at another time, with the same words. Does nothing if it does not wait any more.
    func move(_ id: String, to date: Date) async throws
    /// Everything, at once and without knowing what was given.
    func removeAll()
}

struct AlertMessage: Equatable, Sendable {
    let id: String
    let title: String
    let body: String
    /// What a tap opens.
    let category: String
}

/// The person's choices and which alerts were given, in their own folder.
protocol AlertMemory: Sendable {
    func settings() async -> AlertSettings
    func save(_ settings: AlertSettings) async throws
    func known() async -> Set<BudgetAlert>
    func remember(_ alerts: Set<BudgetAlert>) async throws
}
