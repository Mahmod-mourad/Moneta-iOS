import Core

/// What a person who logs out or deletes their account was promised: nothing of theirs stays here. It is written down
/// before the session ends, because the app may be stopped in between, or the answer of the server may be lost.
struct LeaveUseCase {
    let notes: any LeaveNoteRepository
    let lock: any AppLockRepository

    /// Without the note the request goes ahead: it only matters when something else goes wrong too.
    func begin(_ request: LeaveRequest) {
        attempt("saved") { try notes.save(request) }
    }

    /// The person is still here, or their data is gone.
    func forget() {
        attempt("removed") { try notes.remove() }
    }

    /// Whether the person asked to leave and it is not finished. An unreadable note counts, so that nothing is shown by
    /// mistake.
    func isUnfinished() -> Bool {
        do { return try notes.request() != nil } catch { return true }
    }

    /// There is no session any more. True when the person had asked to leave, so their data has to go.
    func isDue() -> Bool {
        guard let request = try? notes.request() else { return false }
        if request == .deleteAccount { attempt("followed for the app lock") { try lock.setEnabled(false) } }
        return true
    }

    private func attempt(_ name: String, _ step: () throws -> Void) {
        do { try step() } catch {
            let logger = AppLogger.make(category: "auth")
            logger.error("The note about a person who leaves could not be \(name, privacy: .public)")
        }
    }
}
