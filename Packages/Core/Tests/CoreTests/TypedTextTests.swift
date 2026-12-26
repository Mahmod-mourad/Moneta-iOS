import Foundation
import Testing
@testable import Core

/// Messages, PDF files and web pages put marks around names and numbers that nobody can see. A paste brings them along.
struct TypedTextTests {
    static let marks = [
        "\u{00AD}", "\u{061C}", "\u{200B}", "\u{200E}", "\u{200F}", "\u{202A}", "\u{202B}", "\u{202C}", "\u{202D}",
        "\u{202E}", "\u{2060}", "\u{2066}", "\u{2067}", "\u{2068}", "\u{2069}", "\u{FEFF}"
    ]

    @Test(arguments: marks)
    func takesOutMarksThatNobodyCanSee(mark: String) {
        #expect(TypedText.withoutInvisibleMarks("\(mark)Alex\(mark) Example\(mark)") == "Alex Example")
        #expect(TypedText.withoutInvisibleMarks(mark).isEmpty)
    }

    /// The joiners change how Persian words and some emoji look, so they are not invisible.
    @Test(arguments: ["Layla Hassan", "ليلى حسن", "می\u{200C}خواهم", "👨‍👩‍👧", "❤️", "Zoë", "Line\nBreak", ""])
    func keepsWhatCanBeSeen(text: String) {
        #expect(TypedText.withoutInvisibleMarks(text) == text)
    }

    @Test func turnsArabicAndPersianDigitsIntoPlainOnes() {
        #expect(TypedText.withASCIIDigits("٠١٢٣٤٥٦٧٨٩ ۰۱۲۳۴۵۶۷۸۹") == "0123456789 0123456789")
        #expect(TypedText.withASCIIDigits("DE٨٩ ٫") == "DE89 ٫")
    }

    @Test(arguments: [
        ("12,50", "12.50"), ("١٢٫٥٠", "12.50"), ("۱۲.۵۰", "12.50"), (" 1\u{00A0}000 ", "1000"),
        ("\u{200F}١٢٫٥٠\u{200F}", "12.50"), ("\u{2067}12.50\u{2069}", "12.50"), ("", "")
    ])
    func readsAnAmountAsItIsTyped(text: String, expected: String) {
        #expect(AmountText.normalized(text) == expected)
    }

    /// `1,234` could be a thousand, so it must end up as something that is refused and never as a smaller amount.
    @Test(arguments: ["1,234", "1.234", "1,234.56", "1.234,56", "1٬234", "5\u{FE0F}\u{20E3}0", "1\u{0301}2"])
    func anAmountThatCanBeReadInTwoWaysIsRefused(text: String) {
        #expect(Money(decimalString: AmountText.normalized(text), currency: .eur) == nil)
    }
}
