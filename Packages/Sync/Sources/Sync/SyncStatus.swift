import Core

/// What to tell the person about the edits on this phone.
public struct SyncStatus: Equatable, Sendable {
    public enum Phase: Equatable, Sendable {
        case idle
        case syncing
        /// The last run failed. It is tried again by itself.
        case waiting(AppError)
    }

    public var phase: Phase
    /// Edits the server does not have yet.
    public var pending: Int
    /// Edits that wait for the person.
    public var needsAttention: Int

    public init(phase: Phase = .idle, pending: Int = 0, needsAttention: Int = 0) {
        self.phase = phase
        self.pending = pending
        self.needsAttention = needsAttention
    }
}
