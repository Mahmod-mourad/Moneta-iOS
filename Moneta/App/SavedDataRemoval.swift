import Core
import Foundation

/// What a chosen log out removes from the device, in the order that keeps the next person's data.
///
/// The cached data is erased first, which takes time. Someone may sign in during that wait, so the
/// person to keep is asked for after the wait, not before it. Asking before would delete the new
/// person's folder along with the old one.
struct SavedDataRemoval {
    private static let key = "savedData.removalIsPending"
    let storage: UserStorage
    /// Remembers a removal that did not come to its end.
    let defaults: UserDefaults
    /// The id of whoever is signed in right now, or nil.
    let currentUserID: @MainActor () -> String?

    /// Before the first wait: the app may be stopped at any time after it.
    func start() { defaults.set(true, forKey: Self.key) }

    @MainActor
    func run(erase: () async -> Void) async throws {
        await erase()
        try storage.removeAll(except: currentUserID())
        defaults.removeObject(forKey: Self.key)
    }

    /// Someone else signed in, and everything of the person before is gone. Tried again at the next start, it would delete
    /// what the new person saved.
    static func isDone(defaults: UserDefaults) { defaults.removeObject(forKey: key) }

    /// True when a log out promised that everything would go, and it did not come to that.
    static func isPending(defaults: UserDefaults) -> Bool { defaults.bool(forKey: key) }

    /// At the start of the app, before anyone is signed in. The log out promised that everything would go.
    static func finishInterrupted(storage: UserStorage, defaults: UserDefaults) {
        guard isPending(defaults: defaults) else { return }
        do {
            try storage.removeAll()
            defaults.removeObject(forKey: key)
        } catch {
            AppLogger.make(category: "app").error("Saved data of an earlier log out could not be removed")
        }
    }
}
