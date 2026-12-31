import Core
import CryptoKit
import Foundation
import Testing
@testable import Transfers

/// The same example is in the tests of the backend, of the mock bank and of the React Native app
/// (`apps/transfers/test/transfer-approval.json` there). If this one changes, none of them understands this app.
struct SigningPayloadTests {
    private let payload = """
    moneta-transfer-v1
    qt_00001
    acc_main
    25.00
    EUR
    DE84370400440000000003
    00000000-0000-4000-8000-000000000001
    """
    private let publicKey = "MFkwEwYHKoZIzj0CAQYIKoZIzj0DAQcDQgAEuYYLMxhqBkiF/3w7uQ+QSGnoPDgzLxviTHqvf2ybUFOd"
        + "fmHFbFt2jC7BFRtAgospwUUYrmfcLkJFtmT3FBIdFA=="
    private let signature = "MEQCIDJPUdhxlM/qDzyAjhPrguZ2mtWXFqqYfRHjITmQTyr2"
        + "AiBluUKFq31WRCp+zWmNPgzAYDKSmaIqdm89dgdQ8rDquw=="

    private func example(
        amount text: String = "25", iban: String = "de84 3704 0044 0000 0000 03", quoteID: String = "qt_00001"
    ) -> TransferReview {
        let typed = draft(amount: text, iban: iban)
        let price = Quote(
            id: quoteID, fromAccountID: "acc_main", amount: amount(text), rate: nil,
            fee: amount("0.00"), debit: amount(text), expiresAt: moment
        )
        return TransferReview(draft: typed, transfer: validated(typed), quote: price)
    }

    private let exampleKey = IdempotencyKey("00000000-0000-4000-8000-000000000001")

    @Test func theBytesAreTheOnesThatTheBankBuilds() throws {
        let made = try #require(SigningPayload.make(for: example(), key: exampleKey))
        #expect(String(bytes: made, encoding: .utf8) == payload)
        let bank = try P256.Signing.PublicKey(derRepresentation: #require(Data(base64Encoded: publicKey)))
        let signed = try P256.Signing.ECDSASignature(derRepresentation: #require(Data(base64Encoded: signature)))
        #expect(bank.isValidSignature(signed, for: made))
    }

    @Test func anotherAmountRecipientQuoteOrKeyDoesNotFitTheSignature() throws {
        let bank = try P256.Signing.PublicKey(derRepresentation: #require(Data(base64Encoded: publicKey)))
        let signed = try P256.Signing.ECDSASignature(derRepresentation: #require(Data(base64Encoded: signature)))
        let others = [
            SigningPayload.make(for: example(amount: "25.01"), key: exampleKey),
            SigningPayload.make(for: example(iban: validIBAN), key: exampleKey),
            SigningPayload.make(for: example(quoteID: "qt_00002"), key: exampleKey),
            SigningPayload.make(for: example(), key: key)
        ]
        for other in others { #expect(try !bank.isValidSignature(signed, for: #require(other))) }
    }

    /// A line break inside a field would move the lines after it, and two transfers could look alike.
    @Test(arguments: ["qt_1\nacc_other", "qt 1", "", "qt_é"])
    func aFieldThatCouldMoveTheLinesIsNotSigned(quoteID: String) {
        #expect(SigningPayload.make(for: example(quoteID: quoteID), key: exampleKey) == nil)
    }
}
