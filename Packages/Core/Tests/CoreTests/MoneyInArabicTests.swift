@testable import Core
import CoreText
import Foundation
import Testing

/// Arabic text runs from right to left, and the names of some currencies do not.
struct MoneyInArabicTests {
    @Test(arguments: ["ar", "ar-EG", "ar-AE"])
    func theDollarSignStaysBehindItsLetters(language: String) throws {
        let text = Money(amount: 5, currency: .usd).formatted(locale: Locale(identifier: language))
        let letter = try place(of: "S", in: text)
        let sign = try place(of: "$", in: text)
        #expect(sign > letter, "It reads \"$US\"")
    }

    /// How far from the left edge a character is drawn in a line that runs from right to left.
    private func place(of character: Character, in text: String) throws -> CGFloat {
        let index = try #require(text.firstIndex(of: character))
        var direction = CTWritingDirection.rightToLeft
        let style = withUnsafePointer(to: &direction) { pointer in
            var setting = CTParagraphStyleSetting(
                spec: .baseWritingDirection, valueSize: MemoryLayout<CTWritingDirection>.size, value: pointer
            )
            return CTParagraphStyleCreate(&setting, 1)
        }
        let key = NSAttributedString.Key(kCTParagraphStyleAttributeName as String)
        let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [key: style]))
        return CTLineGetOffsetForStringIndex(line, index.utf16Offset(in: text), nil)
    }
}
