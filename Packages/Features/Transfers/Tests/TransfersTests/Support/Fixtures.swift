import Core
import Foundation
@testable import Transfers

func amount(_ text: String, _ currency: Currency = .eur) -> Money {
    Money(decimalString: text, currency: currency) ?? Money(amount: -999_999, currency: currency)
}

let validIBAN = "DE89370400440532013000"
let otherValidIBAN = "GB82WEST12345698765432"
let moment = Date(timeIntervalSince1970: 1_800_000_000)

func draft(
    amount: String = "100.00", currency: Currency = .eur, name: String = "Alex Example",
    iban: String = validIBAN, reference: String = "Rent", from: String = "acc_main"
) -> TransferDraft {
    TransferDraft(
        fromAccountID: from, amountText: amount, currency: currency,
        recipientName: name, ibanText: iban, reference: reference
    )
}

func validated(_ draft: TransferDraft = draft()) -> ValidatedTransfer {
    guard case let .valid(transfer) = TransferRules.validate(draft) else {
        preconditionFailure("The fixture draft must be valid")
    }
    return transfer
}

func quote(_ id: String = "qt_1", fee: String = "0.00", debit: String = "100.00") -> Quote {
    Quote(
        id: id, fromAccountID: "acc_main", amount: amount("100.00"), rate: nil,
        fee: amount(fee), debit: amount(debit), expiresAt: moment.addingTimeInterval(300)
    )
}

func review(_ draft: TransferDraft = draft(), quoteID: String = "qt_1") -> TransferReview {
    TransferReview(draft: draft, transfer: validated(draft), quote: quote(quoteID))
}

func receipt(_ id: String = "trf_00001", _ status: TransferStatus = .pending) -> TransferReceipt {
    TransferReceipt(
        id: id, status: status, amount: amount("100.00"), debit: amount("100.00"), fee: amount("0.00"),
        rate: nil, recipientName: "Alex Example", iban: validIBAN, reference: "Rent",
        createdAt: moment, updatedAt: moment
    )
}

let approval = TransferApproval(keyID: "key_1", signature: "c2lnbmF0dXJl")
let key = IdempotencyKey("11111111-2222-4333-8444-555555555555")

/// A confirmed transfer, made the only way it can be made: through the machine.
func confirmed(_ review: TransferReview = review(), key: IdempotencyKey = key) -> ConfirmedTransfer {
    guard case let .submitting(confirmed) = try? TransferState.awaitingAuth(review)
        .applying(.ownerConfirmed(quoteID: review.quote.id, key: key, approval: approval))
    else { preconditionFailure("The fixture must confirm") }
    return confirmed
}
