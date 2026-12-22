import Core

/// What a chosen log out removes from the device, in the order that keeps the next person's data.
///
/// The cached data is erased first, which takes time. Someone may sign in during that wait, so the
/// person to keep is asked for after the wait, not before it. Asking before would delete the new
/// person's folder along with the old one.
struct SavedDataRemoval {
    let storage: UserStorage
    /// The id of whoever is signed in right now, or nil.
    let currentUserID: @MainActor () -> String?

    @MainActor
    func run(erase: () async -> Void) async throws {
        await erase()
        try storage.removeAll(except: currentUserID())
    }
}
