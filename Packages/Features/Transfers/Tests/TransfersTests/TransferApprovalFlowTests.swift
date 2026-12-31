import Core
import Foundation
import Testing
@testable import Transfers

/// What stands between the review and "Confirm" on a phone that the bank does not know.
@MainActor
struct TransferApprovalFlowTests {
    let harness = Harness()
    var model: TransferFlowViewModel { harness.model }

    private func reachReview(_ registrations: Result<String, KeyRegistrationError>...) async {
        harness.repository.set { $0.registrations = registrations }
        await harness.reachReview()
    }

    @Test func aNewPhoneCannotConfirmBeforeThePassword() async {
        await reachReview(.failure(.passwordRequired), .success("key_9"))
        #expect(model.approval == .needsPassword(.newKey, problem: nil))
        await model.confirm(locale: harness.english)
        #expect(harness.signer.reasons.isEmpty)
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)

        await model.setUpApproval(password: "secret")
        #expect(model.approval == .ready(keyID: "key_9"))
        #expect(harness.repository.snapshot.submittedKeys.isEmpty, "The password must not send anything by itself")
        harness.repository.set { $0.submits = [.success(receipt())] }
        await model.confirm(locale: harness.english)
        #expect(harness.repository.snapshot.submitted.map(\.approval.keyID) == ["key_9"])
    }

    @Test func anEmptyPasswordIsNotSent() async {
        await reachReview(.failure(.passwordRequired))
        await model.setUpApproval(password: "")
        #expect(harness.repository.snapshot.registered.count == 1)
    }

    @Test func twoLooksAtTheSameTimeAreOne() async {
        harness.signer.set { $0.key = nil }
        async let first: Void = model.prepareApproval()
        async let second: Void = model.prepareApproval()
        _ = await (first, second)
        #expect(harness.signer.snapshot.keysMade == 1)
        #expect(harness.repository.snapshot.registered.count == 1)
    }

    @Test func aBankThatCouldNotBeAskedCanBeAskedAgain() async {
        await reachReview(.failure(.notRegistered(.offline)), .success("key_1"))
        #expect(model.approval == .failed(.offline))
        await model.prepareApprovalAgain()
        #expect(model.approval == .ready(keyID: "key_1"))
    }

    @Test func aKeyThatDiedWithANewFaceNeedsThePasswordAgain() async {
        await reachReview(.success("key_1"), .success("key_2"))
        harness.signer.script(.keyInvalidated)
        await model.confirm(locale: harness.english)
        #expect(model.approval == .needsPassword(.keyInvalidated, problem: nil))
        #expect(harness.repository.snapshot.submittedKeys.isEmpty)
        await model.setUpApproval(password: "secret")
        #expect(model.approval == .ready(keyID: "key_2"))
        #expect(harness.signer.snapshot.keysMade == 1)
    }

    @Test func aRefusedSignatureLooksAtTheKeyAgain() async {
        await reachReview(.success("key_1"), .failure(.passwordRequired))
        harness.repository.set { $0.submits = [.failure(.rejected(.approvalInvalid))] }
        await model.confirm(locale: harness.english)
        guard case .failed(.rejected(.approvalInvalid, _)) = model.state else { Issue.record("not refused"); return }
        await model.prepareApproval()
        #expect(model.approval == .needsPassword(.newKey, problem: nil))
    }

    /// The bank compares the signature with the key of the request, so it has to be the one that is sent.
    @Test func theSignatureIsForTheKeyThatIsSent() async throws {
        await reachReview(.success("key_1"))
        harness.repository.set { $0.submits = [.success(receipt())] }
        await model.confirm(locale: harness.english)
        let sent = try #require(harness.repository.snapshot.submitted.first)
        #expect(harness.signer.snapshot.signed == [SigningPayload.make(for: sent.review, key: sent.key)])
    }

    /// A lost answer: the same signature goes out again, and nobody is asked for a face twice.
    @Test func aSecondSendCarriesTheSameSignature() async {
        await reachReview(.success("key_1"))
        harness.repository.set {
            $0.submits = [.failure(.unknownOutcome), .success(receipt())]
            $0.lookups = [.success(nil)]
        }
        await model.confirm(locale: harness.english)
        let sent = harness.repository.snapshot.submitted
        #expect(sent.count == 2)
        #expect(Set(sent.map(\.approval.signature)).count == 1)
        #expect(harness.signer.reasons.count == 1)
    }
}
