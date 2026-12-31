import CryptoKit
import Foundation
import Synchronization
@testable import Transfers

/// A phone with a scripted owner. It signs with a real key, remembers what it was asked, and can be held open.
final class FakeSigner: TransferSigner {
    struct Phone {
        var key: P256.Signing.PrivateKey? = P256.Signing.PrivateKey()
        /// What the next checks end with. Nil passes, and so does everything after the last one.
        var answers: [SignerProblem?] = []
        var cannotMakeKey: SignerProblem?
        var reasons: [String] = []
        var signed: [Data] = []
        var keysMade = 0
        var holdsNext = false
        var waiting: CheckedContinuation<Void, Never>?
    }

    private let phone = Mutex(Phone())

    func set(_ change: (inout Phone) -> Void) { phone.withLock { change(&$0) } }
    func script(_ answers: SignerProblem?...) { set { $0.answers = answers } }

    var snapshot: Phone { phone.withLock { $0 } }
    var reasons: [String] { snapshot.reasons }
    var isWaiting: Bool { snapshot.waiting != nil }

    /// The next check waits until `release()`.
    func hold() { set { $0.holdsNext = true } }

    func release() {
        let waiting = phone.withLock { phone in
            defer { phone.waiting = nil }
            return phone.waiting
        }
        waiting?.resume()
    }

    var keepsKeyInSoftware: Bool { true }

    func publicKey() async throws(SignerProblem) -> Data? { snapshot.key?.publicKey.derRepresentation }

    func makeKey() async throws(SignerProblem) -> Data {
        let problem = phone.withLock { phone in
            if phone.cannotMakeKey == nil {
                phone.key = P256.Signing.PrivateKey()
                phone.keysMade += 1
            }
            return phone.cannotMakeKey
        }
        if let problem { throw problem }
        guard let key = snapshot.key else { throw .failed }
        return key.publicKey.derRepresentation
    }

    func sign(_ payload: Data, reason: String) async throws(SignerProblem) -> Data {
        let waits = phone.withLock { phone in
            phone.reasons.append(reason)
            defer { phone.holdsNext = false }
            return phone.holdsNext
        }
        if waits { await withCheckedContinuation { continuation in set { $0.waiting = continuation } } }
        let problem = phone.withLock { $0.answers.isEmpty ? nil : $0.answers.removeFirst() }
        if let problem { throw problem }
        guard let key = snapshot.key, let signature = try? key.signature(for: payload) else { throw .keyInvalidated }
        set { $0.signed.append(payload) }
        return signature.derRepresentation
    }

    func deleteKey() throws(SignerProblem) { set { $0.key = nil } }
}
