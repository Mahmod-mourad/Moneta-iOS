import Core
import Foundation

/// What the person has typed so far. Nothing here is checked yet: see ``TransferRules``.
struct TransferDraft: Equatable, Sendable {
    var fromAccountID: String
    var amountText = ""
    var currency: Currency
    var recipientName = ""
    var ibanText = ""
    var reference = ""
}

/// A draft that passed every rule. Only this type is ever priced or sent.
struct ValidatedTransfer: Equatable, Sendable {
    let fromAccountID: String
    let amount: Money
    let recipientName: String
    let iban: IBAN
    let reference: String
}
