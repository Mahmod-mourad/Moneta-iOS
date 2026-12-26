import Core
import Testing
@testable import Transfers

struct TransferRulesTests {
    private func issues(_ draft: TransferDraft) -> [TransferField: FieldIssue] {
        guard case let .invalid(issues) = TransferRules.validate(draft) else { return [:] }
        return issues
    }

    @Test func aGoodDraftIsValidAndTrimmed() {
        let result = TransferRules.validate(draft(
            name: "  Alex Example  ",
            iban: "de89 3704 0044 0532 0130 00",
            reference: " Rent "
        ))
        guard case let .valid(transfer) = result else { Issue.record("not valid"); return }
        #expect(transfer.amount == amount("100.00"))
        #expect(transfer.recipientName == "Alex Example")
        #expect(transfer.iban.value == validIBAN)
        #expect(transfer.reference == "Rent")
    }

    @Test(arguments: [
        ("", FieldIssue.amountMissing), ("   ", .amountMissing), ("abc", .amountInvalid), ("1.234", .amountInvalid),
        ("1.2.3", .amountInvalid), ("-5", .amountInvalid), ("0", .amountNotPositive), ("0.00", .amountNotPositive),
        ("1000000000", .amountTooLarge), ("999999999.99", nil)
    ])
    func checksTheAmount(text: String, issue: FieldIssue?) {
        #expect(issues(draft(amount: text))[.amount] == issue)
    }

    @Test(arguments: [("12,50", "12.50"), ("١٢٫٥٠", "12.50"), ("۱۲.۵۰", "12.50"), (" 1 000 ", "1000")])
    func readsAmountsTypedInOtherWays(text: String, expected: String) {
        #expect(AmountText.normalized(text) == expected)
        guard case let .valid(transfer) = TransferRules.validate(draft(amount: text)) else {
            Issue.record("not valid: \(text)")
            return
        }
        #expect(transfer.amount.amount == amount(expected).amount)
    }

    @Test func checksTheRecipientName() {
        #expect(issues(draft(name: ""))[.recipientName] == .nameMissing)
        #expect(issues(draft(name: "   "))[.recipientName] == .nameMissing)
        #expect(issues(draft(name: String(repeating: "a", count: 71)))[.recipientName] == .nameTooLong)
        #expect(issues(draft(name: "Line\nBreak"))[.recipientName] == .nameTooLong)
        #expect(issues(draft(name: "\u{200F}"))[.recipientName] == .nameMissing)
        #expect(issues(draft(name: String(repeating: "a", count: 70)))[.recipientName] == nil)
    }

    /// Copied from a message in Arabic. Nobody can see these marks, so nobody could correct a refused field.
    /// They must not reach the Face ID text either, where they would change the order of the words.
    @Test(arguments: [
        "\u{200F}", "\u{200E}", "\u{061C}", "\u{202E}", "\u{2067}", "\u{2069}", "\u{200B}", "\u{FEFF}"
    ])
    func marksThatNobodyCanSeeAreTakenOutOfAPaste(mark: String) {
        let result = TransferRules.validate(draft(
            amount: "\(mark)12.50\(mark)", name: "\(mark)Alex \(mark)Example\(mark)",
            iban: "\(mark)\(validIBAN)\(mark)", reference: "\(mark)Rent\(mark)"
        ))
        guard case let .valid(transfer) = result else { Issue.record("refused: \(result)"); return }
        #expect(transfer.amount == amount("12.50"))
        #expect(transfer.recipientName == "Alex Example")
        #expect(transfer.iban.value == validIBAN)
        #expect(transfer.reference == "Rent")
    }

    @Test(arguments: [
        ("", FieldIssue.ibanMissing), ("\u{200F} ", .ibanMissing),
        ("DE89370400440532013001", .ibanInvalid(.invalidChecksum)),
        ("DE89", .ibanInvalid(.invalidLength)), ("DE89-3704-0044-0532-0130-00", .ibanInvalid(.invalidCharacters))
    ])
    func checksTheIBAN(text: String, issue: FieldIssue) {
        #expect(issues(draft(iban: text))[.iban] == issue)
    }

    @Test func needsASourceAccount() {
        #expect(issues(draft(from: ""))[.account] == .accountMissing)
        #expect(issues(draft())[.account] == nil)
    }

    @Test func checksTheReference() {
        #expect(issues(draft(reference: String(repeating: "a", count: 141)))[.reference] == .referenceTooLong)
        #expect(issues(draft(reference: ""))[.reference] == nil)
        #expect(issues(draft(reference: "Line\nBreak"))[.reference] == .referenceTooLong)
    }

    @Test func reportsEveryBadFieldAtOnce() {
        let all = issues(draft(amount: "x", name: "", iban: "x"))
        #expect(Set(all.keys) == [.amount, .recipientName, .iban])
    }

    @Test func aFieldIssueNeverCarriesWhatWasTyped() {
        let text = "SECRET-NAME-123"
        let description = String(describing: issues(draft(amount: text, iban: text)))
        #expect(!description.contains(text))
    }
}
