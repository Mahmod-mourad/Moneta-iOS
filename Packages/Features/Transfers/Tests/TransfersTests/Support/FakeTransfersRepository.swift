import Foundation
import Synchronization
@testable import Transfers

/// A repository whose answers the test scripts, and that remembers what it was asked.
final class FakeTransfersRepository: TransfersRepository {
    struct Script {
        var quotes: [Result<Quote, TransferError>] = []
        var submits: [Result<TransferReceipt, TransferError>] = []
        var lookups: [Result<TransferReceipt?, TransferError>] = []
        var statuses: [Result<TransferReceipt, TransferError>] = []
        var submittedKeys: [String] = []
        var lookedUpKeys: [String] = []
        var statusCalls = 0
        var quoteCalls = 0
        /// What the person does while the price is on its way.
        var beforeQuote: (@Sendable () async -> Void)?
    }

    private let script = Mutex(Script())

    func set(_ change: (inout Script) -> Void) {
        script.withLock { change(&$0) }
    }

    var snapshot: Script { script.withLock { $0 } }

    private func next<T>(_ keyPath: WritableKeyPath<Script, [T]>, _ script: inout Script) -> T? {
        script[keyPath: keyPath].isEmpty ? nil : script[keyPath: keyPath].removeFirst()
    }

    func quote(for _: ValidatedTransfer) async throws(TransferError) -> Quote {
        let (result, meanwhile) = script.withLock { script in
            script.quoteCalls += 1
            return (next(\.quotes, &script), script.beforeQuote)
        }
        await meanwhile?()
        return try (result ?? .failure(.notSent(.unknown))).get()
    }

    func submit(_ confirmed: ConfirmedTransfer) async throws(TransferError) -> TransferReceipt {
        let result = script.withLock { script in
            script.submittedKeys.append(confirmed.key.value)
            return next(\.submits, &script)
        }
        return try (result ?? .failure(.unknownOutcome)).get()
    }

    func receipt(id _: String) async throws(TransferError) -> TransferReceipt {
        let result = script.withLock { script in
            script.statusCalls += 1
            return next(\.statuses, &script)
        }
        return try (result ?? .failure(.unknownOutcome)).get()
    }

    func receipt(forKey key: IdempotencyKey) async throws(TransferError) -> TransferReceipt? {
        let result = script.withLock { script in
            script.lookedUpKeys.append(key.value)
            return next(\.lookups, &script)
        }
        return try (result ?? .failure(.unknownOutcome)).get()
    }
}
