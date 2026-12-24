import Core
import Foundation

/// One run: brings in the changes of every feature, and then sends the edits in order.
struct SyncRun {
    let participants: [any SyncParticipant]
    let queue: SyncQueue
    /// Throws when the run has to stop.
    let checkOpen: @Sendable () throws -> Void
    /// The queue changed.
    let onProgress: @Sendable () async -> Void

    /// Returns the last failure that stopped a part and not the rest.
    func execute() async throws -> (any Error)? {
        let (behind, pullFailure) = try await pullEverything()
        return try await sendEverything(except: behind) ?? pullFailure
    }

    /// The collections that could not be read, and why. They send nothing in this run, and the others go on.
    private func pullEverything() async throws -> (Set<String>, (any Error)?) {
        var behind: Set<String> = []
        var failure: (any Error)?
        for participant in participants {
            try checkOpen()
            do {
                try await participant.pull()
            } catch let error as AppError where error.isAboutOneRequest {
                behind.insert(participant.collection)
                failure = error
            }
        }
        return (behind, failure)
    }

    private func sendEverything(except behind: Set<String>) async throws -> (any Error)? {
        var failure: (any Error)?
        // Later edits of a document build on earlier ones, so they wait together.
        var blocked: Set<[String]> = []
        for operation in try await queue.all() where !behind.contains(operation.collection) {
            try checkOpen()
            let document = [operation.collection, operation.documentID]
            guard !blocked.contains(document) else { continue }
            guard operation.state == .pending,
                  let participant = participants.first(where: { $0.collection == operation.collection })
            else {
                blocked.insert(document)
                continue
            }
            do {
                if try await send(operation, to: participant) == false { blocked.insert(document) }
            } catch let error as AppError where error == .unknown || error == .serverUnavailable {
                // It may be about this one edit, which must not hold back the rest for ever.
                try await queue.countAttempt(operation.id)
                blocked.insert(document)
                failure = error
            } catch {
                if !(error is CancellationError) { try await queue.countAttempt(operation.id) }
                throw error
            }
        }
        return failure
    }

    private func send(_ operation: SyncOperation, to participant: any SyncParticipant) async throws -> Bool {
        let result = try await participant.push(operation)
        switch result {
        case .sent: try await queue.remove([operation.id])
        case .needsDecision: try await queue.set(.needsDecision, for: operation.id)
        case .refused: try await queue.set(.refused, for: operation.id)
        }
        await onProgress()
        return result == .sent
    }
}

private extension AppError {
    /// The server was there and could not answer this. Without a connection or a session nothing else works either.
    var isAboutOneRequest: Bool {
        switch self {
        case .serverUnavailable, .unknown, .notFound, .validation: true
        case .offline, .timeout, .unauthorized, .sessionExpired, .rateLimited: false
        }
    }
}
