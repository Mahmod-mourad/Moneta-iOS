import Foundation
import Testing
@testable import Transfers

struct TransferStringsTests {
    @Test(arguments: TransferMessage.allKeys, ["en", "ar", "de"])
    func everyMessageHasAnEnglishAndAnArabicString(key: String, language: String) {
        let text = TransferStrings.string(key, locale: Locale(identifier: language))
        #expect(text != key, "\(key) has no \(language) string")
        #expect(!text.isEmpty)
    }

    @Test(arguments: [
        "transfers.form.amount", "transfers.review.confirm", "transfers.result.completed",
        "transfers.result.unknown.detail", "transfers.confirm.reason", "transfers.sending"
    ], ["en", "ar", "de"])
    func theScreenTextsAreTranslated(key: String, language: String) {
        #expect(TransferStrings.string(key, locale: Locale(identifier: language)) != key)
    }

    @Test(arguments: ApprovalView.keys, ["en", "ar", "de"])
    func theApprovalStepIsTranslated(key: String, language: String) {
        #expect(TransferStrings.string(key, locale: Locale(identifier: language)) != key)
    }

    @Test func theArabicTextDiffersFromTheEnglish() {
        let english = TransferStrings.string("transfers.review.confirm", locale: Locale(identifier: "en"))
        let arabic = TransferStrings.string("transfers.review.confirm", locale: Locale(identifier: "ar"))
        #expect(english != arabic)
    }

    @Test func theConfirmationPromptKeepsItsThreePlaceholdersInBothLanguages() {
        for language in ["en", "ar", "de"] {
            let text = TransferStrings.string("transfers.confirm.reason", locale: Locale(identifier: language))
            for placeholder in ["%1$@", "%2$@", "%3$@"] { #expect(
                text.contains(placeholder),
                "\(language): \(placeholder)"
            ) }
        }
    }
}
