import Core
import CryptoKit
import Foundation
import LocalAuthentication
import Testing
@testable import Transfers

struct ApproveTransferUseCaseTests {
    private let signer = FakeSigner()
    private let repository = FakeTransfersRepository()
    private var useCase: ApproveTransferUseCase { ApproveTransferUseCase(signer: signer, repository: repository) }

    @Test func aKeyThatTheBankKnowsNeedsNoPassword() async throws {
        repository.set { $0.registrations = [.success("key_1")] }
        #expect(await useCase.prepare() == .ready(keyID: "key_1"))
        let asked = try #require(repository.snapshot.registered.first)
        #expect(asked.publicKey == signer.snapshot.key?.publicKey.derRepresentation)
        #expect(asked.password == nil)
        #expect(signer.snapshot.keysMade == 0)
    }

    @Test func aNewPhoneMakesOneKeyAndRegistersItWithThePassword() async {
        signer.set { $0.key = nil }
        repository.set {
            $0.registrations = [.failure(.passwordRequired), .failure(.wrongPassword), .success("key_1")]
        }
        #expect(await useCase.prepare() == .needsPassword(.newKey, problem: nil))
        #expect(await useCase.setUp(password: "typo", because: .newKey) == .needsPassword(.newKey, problem: .wrong))
        #expect(await useCase.setUp(password: "right", because: .newKey) == .ready(keyID: "key_1"))
        #expect(signer.snapshot.keysMade == 1)
        #expect(repository.snapshot.registered.map(\.password) == [nil, "typo", "right"])
        #expect(Set(repository.snapshot.registered.map(\.publicKey)).count == 1)
    }

    @Test func noAnswerIsNotAWrongPassword() async {
        repository.set {
            $0.registrations = [.failure(.notRegistered(.offline)), .failure(.notRegistered(.rateLimited))]
        }
        #expect(await useCase.prepare() == .failed(.offline))
        #expect(await useCase.setUp(password: "right", because: .keyInvalidated)
            == .needsPassword(.keyInvalidated, problem: .notChecked(.rateLimited)))
    }

    @Test func aPhoneThatCannotMakeAKeyAsksTheBankNothing() async {
        signer.set { ($0.key, $0.cannotMakeKey) = (nil, .notEnrolled) }
        #expect(await useCase.prepare() == .unavailable(.notEnrolled))
        #expect(repository.snapshot.registered.isEmpty)
    }

    @Test func itSignsExactlyTheReviewWithItsKey() async throws {
        let approval = try await useCase.approve(review(), key: key, keyID: "key_1", reason: "Send")
        #expect(approval.keyID == "key_1")
        #expect(signer.snapshot.signed == [SigningPayload.make(for: review(), key: key)])
        let signature = try P256.Signing.ECDSASignature(
            derRepresentation: #require(Data(base64Encoded: approval.signature))
        )
        let bank = try #require(signer.snapshot.key).publicKey
        #expect(try bank.isValidSignature(signature, for: #require(SigningPayload.make(for: review(), key: key))))
    }

    @Test func onlyADeadKeyIsThrownAway() async {
        for problem in SignerProblem.allCases {
            signer.set { $0.key = P256.Signing.PrivateKey() }
            signer.script(problem)
            let thrown = await #expect(throws: SignerProblem.self) {
                try await useCase.approve(review(), key: key, keyID: "key_1", reason: "Send")
            }
            #expect(thrown == problem)
            #expect((signer.snapshot.key == nil) == (problem == .keyInvalidated), "\(problem)")
        }
    }
}

struct SignerProblemTests {
    @Test(arguments: [
        (LAError.Code.userCancel, SignerProblem.cancelled), (.systemCancel, .cancelled), (.appCancel, .cancelled),
        (.userFallback, .cancelled), (.authenticationFailed, .notRecognised), (.biometryLockout, .lockedOut),
        (.biometryNotEnrolled, .notEnrolled), (.passcodeNotSet, .notEnrolled), (.biometryNotAvailable, .noHardware),
        (.invalidContext, .failed)
    ])
    func eachAnswerOfTheOwnerCheckHasItsMeaning(code: LAError.Code, expected: SignerProblem) {
        #expect(SignerProblem(ownerCheck: LAError(code)) == expected)
    }

    /// The owner passed, and the key still said no.
    @Test(arguments: [
        (LAErrorDomain, LAError.Code.authenticationFailed.rawValue, SignerProblem.keyInvalidated),
        (LAErrorDomain, LAError.Code.systemCancel.rawValue, .cancelled),
        (NSOSStatusErrorDomain, Int(errSecInteractionNotAllowed), .failed),
        (NSOSStatusErrorDomain, Int(errSecAuthFailed), .keyInvalidated)
    ])
    func aRefusedSignatureMeansADeadKeyUnlessTheAppWasAway(domain: String, code: Int, expected: SignerProblem) {
        #expect(SignerProblem(signing: CFErrorCreate(nil, domain as CFString, code, nil)) == expected)
    }

    @Test func aFailureWithoutAReasonKeepsTheKey() {
        #expect(SignerProblem(signing: nil) == .failed)
        #expect(SignerProblem(ownerCheck: nil) == .failed)
    }
}
