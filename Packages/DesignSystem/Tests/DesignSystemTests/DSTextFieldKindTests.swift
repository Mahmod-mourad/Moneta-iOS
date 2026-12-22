@testable import DesignSystem
import Testing
import UIKit

struct DSTextFieldKindTests {
    @Test func aPlainFieldKeepsTheSystemDefaults() {
        let kind = DSTextFieldKind.plain
        #expect(kind.autocorrects)
        #expect(kind.capitalizesAutomatically)
        #expect(kind.keyboard == .default)
        #expect(kind.contentType == nil)
        #expect(!kind.canRevealText)
    }

    @Test func anEmailFieldUsesTheEmailKeyboardAndNeverAutocorrectsOrCapitalizes() {
        let kind = DSTextFieldKind.email
        #expect(!kind.autocorrects)
        #expect(!kind.capitalizesAutomatically)
        #expect(kind.keyboard == .emailAddress)
        #expect(kind.contentType == .emailAddress)
        #expect(!kind.canRevealText)
    }

    @Test func aPasswordFieldIsFillableByTheSystemAndCanBeRevealed() {
        let kind = DSTextFieldKind.password
        #expect(!kind.autocorrects)
        #expect(!kind.capitalizesAutomatically)
        #expect(kind.keyboard == .default)
        #expect(kind.contentType == .password)
        #expect(kind.canRevealText)
    }

    @Test func onlyAPasswordFieldIsEverHiddenOrRevealable() {
        #expect(DSTextFieldKind.allCases.filter(\.canRevealText) == [.password])
    }

    @Test func decimalAndCodeFieldsDoNotAutocorrect() {
        for kind in [DSTextFieldKind.decimal, .code] {
            #expect(!kind.autocorrects)
            #expect(!kind.capitalizesAutomatically)
            #expect(!kind.canRevealText)
        }
        #expect(DSTextFieldKind.decimal.keyboard == .decimalPad)
        #expect(DSTextFieldKind.code.capitalizesCharacters)
        #expect(DSTextFieldKind.plain.keyboard == .default)
    }

    @Test func onlyEmailAmountAndCodeAreWrittenLeftToRight() {
        #expect(DSTextFieldKind.allCases.filter(\.isLeftToRight) == [.email, .decimal, .code])
    }
}
