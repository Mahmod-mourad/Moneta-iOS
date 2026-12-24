import Foundation

/// One edit the person made that the server may not have yet. Kept on the phone until the server has it.
public struct SyncOperation: Identifiable, Equatable, Sendable {
    public enum State: String, Sendable {
        /// Waits for its turn.
        case pending
        /// The same thing was changed elsewhere, and only the person can say which one is right.
        case needsDecision
        /// The server will never accept it as it is.
        case refused
    }

    /// The same for every try, so that a server can recognise one it already has.
    public let id: UUID
    /// Which participant it belongs to, such as "transaction-notes".
    public let collection: String
    public let documentID: String
    /// The edit in the participant's own format.
    public let payload: Data
    /// How often sending it failed.
    public let attempts: Int
    public let state: State
}

/// How sending one operation ended, when the server gave an answer. Anything else is thrown.
public enum SyncPushResult: Equatable, Sendable {
    /// The server has it, also when it already had it from an earlier try whose answer was lost.
    case sent
    case needsDecision
    case refused
}

/// A feature whose data is synced. The engine knows nothing about what is in it.
public protocol SyncParticipant: Sendable {
    var collection: String { get }
    /// Brings in what changed on the server. Runs before any edit is sent.
    func pull() async throws
    /// Sends one edit. It may be called again with the same one, after a crash or a lost answer, so it has to
    /// recognise what the server already has.
    func push(_ operation: SyncOperation) async throws -> SyncPushResult
}
