import Testing
@testable import Transfers

/// Every state against every event. The table of legal moves is written out by hand below, in the
/// words of the spec, and is independent of the machine: the test fails for a move that is allowed
/// but should not be, and for a move that should work but is refused.
struct TransferMachineTests {
    private struct Case: CustomTestStringConvertible {
        let label: String
        let state: TransferState
        var testDescription: String { label }
    }

    private struct Move: CustomTestStringConvertible {
        let label: String
        let event: TransferEvent
        var testDescription: String { label }
    }

    private static let confirmedTransfer = confirmed()
    private static let editedDraft = draft(amount: "55.00")
    private static let freshDraft = draft(amount: "")

    private static let states: [Case] = [
        Case(label: "draft", state: .draft(draft(), notice: nil)),
        Case(label: "draftWithNotice", state: .draft(draft(), notice: .balanceChanged)),
        Case(label: "awaitingAuth", state: .awaitingAuth(review())),
        Case(label: "submitting", state: .submitting(confirmedTransfer)),
        Case(label: "outcomeUnknown", state: .outcomeUnknown(confirmedTransfer)),
        Case(label: "pending", state: .pending(receipt())),
        Case(label: "completed", state: .completed(receipt("trf_00001", .completed))),
        Case(label: "failedRejected", state: .failed(.rejected(.insufficientFunds, draft()))),
        Case(label: "failedDeclined", state: .failed(.declined(receipt("trf_00001", .failed)))),
        Case(label: "cancelled", state: .cancelled)
    ]

    private static let moves: [Move] = [
        Move(label: "restored", event: .restored(SentTransfer(confirmedTransfer, sentAt: moment))),
        Move(label: "forgotten", event: .forgotten),
        Move(label: "reviewed", event: .reviewed(review())),
        Move(label: "edited", event: .edited(editedDraft)),
        Move(label: "ownerConfirmed", event: confirmation(of: "qt_1")),
        Move(label: "ownerConfirmedForAnotherQuote", event: confirmation(of: "qt_OTHER")),
        Move(label: "acceptedPending", event: .accepted(receipt())),
        Move(label: "acceptedCompleted", event: .accepted(receipt("trf_00001", .completed))),
        Move(label: "acceptedFailed", event: .accepted(receipt("trf_00001", .failed))),
        Move(label: "rejected", event: .rejected(.limitExceeded)),
        Move(label: "conflictedWithNewReview", event: .conflicted(review(quoteID: "qt_2"))),
        Move(label: "conflictedWithoutReview", event: .conflicted(nil)),
        Move(label: "outcomeUnknown", event: .outcomeUnknown),
        Move(label: "notSent", event: .notSent),
        Move(label: "resent", event: .resent),
        Move(label: "settledSameTransfer", event: .settled(receipt("trf_00001", .completed))),
        Move(label: "settledOtherTransfer", event: .settled(receipt("trf_OTHER", .completed))),
        Move(label: "cancelled", event: .cancelled),
        Move(label: "backToDraft", event: .backToDraft),
        Move(label: "startedOver", event: .startedOver(freshDraft))
    ]

    /// The only legal moves, as "state + move" to the name of the state they lead to.
    private static let legal: [String: String] = [
        "draft+restored": "outcomeUnknown", "draftWithNotice+restored": "outcomeUnknown",
        "outcomeUnknown+forgotten": "draft",
        "draft+reviewed": "awaitingAuth", "draft+edited": "draft", "draft+cancelled": "cancelled",
        "draftWithNotice+reviewed": "awaitingAuth", "draftWithNotice+edited": "draft",
        "draftWithNotice+cancelled": "cancelled",
        "awaitingAuth+ownerConfirmed": "submitting", "awaitingAuth+edited": "draft",
        "awaitingAuth+cancelled": "cancelled",
        "submitting+acceptedPending": "pending", "submitting+acceptedCompleted": "completed",
        "submitting+acceptedFailed": "failed", "submitting+rejected": "failed",
        "submitting+conflictedWithNewReview": "awaitingAuth", "submitting+conflictedWithoutReview": "draft",
        "submitting+outcomeUnknown": "outcomeUnknown", "submitting+notSent": "awaitingAuth",
        "outcomeUnknown+acceptedPending": "pending", "outcomeUnknown+acceptedCompleted": "completed",
        "outcomeUnknown+acceptedFailed": "failed", "outcomeUnknown+resent": "submitting",
        "pending+settledSameTransfer": "completed", "pending+startedOver": "draft",
        "completed+startedOver": "draft", "cancelled+startedOver": "draft",
        "failedRejected+backToDraft": "draft", "failedRejected+startedOver": "draft",
        "failedDeclined+startedOver": "draft"
    ]

    @Test func everyStateAgainstEveryEvent() {
        var checked = 0
        for state in Self.states {
            for move in Self.moves {
                checked += 1
                let expected = Self.legal["\(state.label)+\(move.label)"]
                let result = Result { try state.state.applying(move.event) }
                if let expected {
                    #expect(
                        (try? result.get())?.name == expected,
                        "\(state.label) + \(move.label) should lead to \(expected)"
                    )
                } else {
                    #expect(throws: IllegalTransition(state: state.state.name, event: move.event.name)) {
                        try result.get()
                    }
                }
            }
        }
        #expect(checked == 200)
        #expect(Self.legal.count == 31)
    }

    @Test func theTableOnlyNamesRealPairs() {
        let labels = Set(Self.states.flatMap { state in Self.moves.map { "\(state.label)+\($0.label)" } })
        #expect(Self.legal.keys.allSatisfy(labels.contains))
    }

    @Test func confirmingKeepsTheExactReviewAndTheKey() throws {
        let reviewed = review(draft(amount: "42.00"))
        let next = try TransferState.awaitingAuth(reviewed).applying(confirmation(of: "qt_1"))
        guard case let .submitting(confirmed) = next else { Issue.record("not submitting"); return }
        #expect(confirmed.review == reviewed)
        #expect(confirmed.key == key)
        #expect(confirmed.approval == approval)
    }

    @Test func aRejectionKeepsTheDraftSoItCanBeFixed() throws {
        let sent = draft(amount: "77.00")
        let state = try TransferState.submitting(confirmed(review(sent))).applying(.rejected(.invalidIBAN))
        #expect(state == .failed(.rejected(.invalidIBAN, sent)))
        #expect(try state.applying(.backToDraft) == .draft(sent, notice: nil))
    }

    @Test func aConflictWithoutANewPriceGoesBackToTheFormWithANotice() throws {
        let sent = draft(amount: "9.00")
        let state = try TransferState.submitting(confirmed(review(sent))).applying(.conflicted(nil))
        #expect(state == .draft(sent, notice: .balanceChanged))
    }

    @Test func aConflictWithANewPriceNeedsANewConfirmation() throws {
        let fresh = review(quoteID: "qt_2")
        let state = try TransferState.submitting(confirmed()).applying(.conflicted(fresh))
        #expect(state == .awaitingAuth(fresh))
        // The old quote id no longer confirms anything.
        #expect(throws: IllegalTransition.self) { try state.applying(confirmation(of: "qt_1")) }
    }

    @Test func aLateConfirmationAfterAnEditIsRefused() throws {
        let editing = try TransferState.awaitingAuth(review()).applying(.edited(draft(amount: "1.00")))
        #expect(throws: IllegalTransition(state: "draft", event: "ownerConfirmed")) {
            try editing.applying(confirmation(of: "qt_1"))
        }
    }

    @Test func aTransferThatNeverLeftThePhoneNeedsANewConfirmation() throws {
        let sent = review()
        let state = try TransferState.submitting(confirmed(sent)).applying(.notSent)
        #expect(state == .awaitingAuth(sent))
    }

    @Test func aFinishedTransferIsNeverChangedByAStatusUpdate() {
        let done = TransferState.completed(receipt("trf_00001", .completed))
        #expect(throws: IllegalTransition.self) { try done.applying(.settled(receipt("trf_00001", .failed))) }
        #expect(done.isFinished)
    }
}

private func confirmation(of quoteID: String) -> TransferEvent {
    .ownerConfirmed(quoteID: quoteID, key: key, approval: approval)
}
