import Core
import Testing
@testable import Transfers

struct SubmitTransferUseCaseTests {
    let repository = FakeTransfersRepository()
    let sent = FakeSentTransferStore(SentTransfer(confirmed(), sentAt: moment))
    var useCase: SubmitTransferUseCase { SubmitTransferUseCase(repository: repository, sent: sent, now: { moment }) }

    @Test func anAcceptedTransferIsReturned() async {
        repository.set { $0.submits = [.success(receipt())] }
        #expect(await useCase.execute(confirmed()) == .accepted(receipt()))
        #expect(repository.snapshot.lookedUpKeys.isEmpty)
    }

    @Test(arguments: [
        (TransferError.rejected(.insufficientFunds), SubmitOutcome.rejected(.insufficientFunds)),
        (.conflict(quoteExpired: false), .conflict(quoteExpired: false)),
        (.conflict(quoteExpired: true), .conflict(quoteExpired: true)),
        (.notSent(.sessionExpired), .notSent(.sessionExpired))
    ])
    func aDefiniteAnswerIsNotLookedUp(error: TransferError, expected: SubmitOutcome) async {
        repository.set { $0.submits = [.failure(error)] }
        #expect(await useCase.execute(confirmed()) == expected)
        #expect(repository.snapshot.lookedUpKeys.isEmpty)
        #expect(repository.snapshot.submittedKeys.count == 1)
    }

    @Test func aTimeoutThenAFoundTransferIsAdoptedWithoutSendingAgain() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.success(receipt())]
        }
        #expect(await useCase.execute(confirmed()) == .accepted(receipt()))
        #expect(repository.snapshot.submittedKeys == [key.value])
        #expect(repository.snapshot.lookedUpKeys == [key.value])
    }

    @Test func aTimeoutThenNothingOnTheServerSendsTheSameRequestAgainWithTheSameKey() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome), .success(receipt())]
            $0.lookups = [.success(nil)]
        }
        #expect(await useCase.execute(confirmed()) == .accepted(receipt()))
        #expect(repository.snapshot.submittedKeys == [key.value, key.value])
    }

    @Test func aTimeoutAndALookupThatAlsoFailsStaysUnknownAndDoesNotResend() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome)]
            $0.lookups = [.failure(.unknownOutcome)]
        }
        #expect(await useCase.execute(confirmed()) == .unknown)
        #expect(repository.snapshot.submittedKeys.count == 1)
    }

    @Test func aResendThatIsAlsoLostStaysUnknown() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(.unknownOutcome)]
            $0.lookups = [.success(nil)]
        }
        #expect(await useCase.execute(confirmed()) == .unknown)
        #expect(repository.snapshot.submittedKeys == [key.value, key.value])
    }

    @Test func checkingStatusFindsATransferAndSendsNothing() async {
        repository.set { $0.lookups = [.success(receipt("trf_00009", .completed))] }
        #expect(await useCase.checkStatus(confirmed()) == .found(receipt("trf_00009", .completed)))
        #expect(repository.snapshot.submittedKeys.isEmpty)
    }

    @Test func checkingStatusTellsNothingFoundFromCouldNotAsk() async {
        repository.set { $0.lookups = [.success(nil), .failure(.notSent(.offline))] }
        #expect(await useCase.checkStatus(confirmed()) == .notFound)
        #expect(await useCase.checkStatus(confirmed()) == .unavailable)
        #expect(repository.snapshot.submittedKeys.isEmpty)
    }

    @Test func aRejectionOnTheResendIsReported() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(.rejected(.limitExceeded))]
            $0.lookups = [.success(nil)]
        }
        #expect(await useCase.execute(confirmed()) == .rejected(.limitExceeded))
    }

    @Test(arguments: [TransferError.notSent(.sessionExpired), .conflict(quoteExpired: false)])
    func aResendThatProvesNothingKeepsTheKeyAndStaysUnknown(error: TransferError) async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(error)]
            $0.lookups = [.success(nil)]
        }
        #expect(await useCase.execute(confirmed()) == .unknown)
    }

    @Test func aPriceThatExpiredBeforeTheResendIsAFinalAnswer() async {
        repository.set {
            $0.submits = [.failure(.unknownOutcome), .failure(.conflict(quoteExpired: true))]
            $0.lookups = [.success(nil)]
        }
        #expect(await useCase.execute(confirmed()) == .conflict(quoteExpired: true))
    }

    @Test func aTransferFoundByKeyThatIsNotTheConfirmedOneIsNotAdopted() async {
        let other = TransferReceipt(
            id: "trf_00002", status: .completed, amount: amount("999.00"), debit: amount("999.00"),
            fee: amount("0.00"), rate: nil, recipientName: "Someone Else", iban: validIBAN, reference: "Rent",
            createdAt: moment, updatedAt: moment
        )
        repository.set { $0.lookups = [.success(other)] }
        #expect(await useCase.checkStatus(confirmed()) == .unavailable)
    }
}
