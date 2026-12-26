import Synchronization

/// Closed while the person's session is over. Asking again by key after a lost answer would otherwise ask as whoever
/// signed in since, hear "never seen", and send the transfer from their session.
final class SessionDoor: Sendable {
    private let closed = Mutex(false)

    var isClosed: Bool { closed.withLock { $0 } }

    func close() { closed.withLock { $0 = true } }
    func open() { closed.withLock { $0 = false } }
}
