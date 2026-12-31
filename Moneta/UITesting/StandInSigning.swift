#if DEBUG
    import CryptoKit
    import Foundation
    import MonetaNetworking
    import Synchronization
    import Transfers

    /// The key of a phone whose owner always answers the same way, for UI tests. The signature itself is a real one.
    ///
    /// The answer comes from `-uiTestingScenario`: `ownerAlwaysFails` and `noPasscode` give no signature.
    final class StandInSigner: TransferSigner {
        private let key = P256.Signing.PrivateKey()
        private let scenario: String

        init(arguments: [String]) {
            scenario = arguments.firstIndex(of: "-uiTestingScenario")
                .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } ?? ""
        }

        /// It looks like a phone, so that pictures of the app show what a person sees.
        var keepsKeyInSoftware: Bool { false }

        func publicKey() async throws(SignerProblem) -> Data? {
            if scenario == "noPasscode" { throw .notEnrolled }
            return key.publicKey.derRepresentation
        }

        func makeKey() async throws(SignerProblem) -> Data { key.publicKey.derRepresentation }

        func sign(_ payload: Data, reason _: String) async throws(SignerProblem) -> Data {
            if scenario == "ownerAlwaysFails" { throw .notRecognised }
            guard let signature = try? key.signature(for: payload) else { throw .failed }
            return signature.derRepresentation
        }

        func deleteKey() throws(SignerProblem) {}
    }

    /// The bank's list of keys. It knows this phone from the start, except with `-standInNewPhone`: then it asks for the
    /// password once, like the real server.
    final class StandInSigningKeys: StandInPart {
        private let isKnown: Mutex<Bool>

        init(arguments: [String]) {
            isKnown = Mutex(!arguments.contains("-standInNewPhone"))
        }

        func handles(_ path: String) -> Bool { path == "/signing-keys" }

        func respond(to request: URLRequest) throws -> HTTPResponse {
            let body = request.httpBody.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: String] }
            if body?["password"] == "moneta-demo-pass" { isKnown.withLock { $0 = true } }
            guard isKnown.withLock({ $0 }) else { return HTTPResponse(status: 403) }
            return HTTPResponse(status: 200, data: Data(#"{"id":"key_stand_in"}"#.utf8))
        }
    }
#endif
