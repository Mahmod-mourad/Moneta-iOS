import Foundation
import Testing
@testable import Transactions

/// The decimal pad types the separator of the phone's region, and the app can be in another language.
struct TypedLimitTests {
    @Test(arguments: ["12,50", "12.50", "12٫50", "١٢٫٥٠", "۱۲٫۵۰", " 12.5 ", "\u{200F}12.50\u{200F}"])
    func readsTheSameLimitInEveryRegion(text: String) {
        #expect(TypedLimit(text) == .amount(Decimal(1250) / 100))
    }

    /// On the way to "12.50", and half a unit without the zero.
    @Test func readsALimitThatIsHalfTyped() {
        #expect(TypedLimit("12.") == .amount(12))
        #expect(TypedLimit("12,") == .amount(12))
        #expect(TypedLimit(".5") == .amount(Decimal(5) / 10))
    }

    @Test(arguments: ["", " ", "\u{200F}"])
    func nothingTypedIsNoLimit(text: String) {
        #expect(TypedLimit(text) == .empty)
    }

    /// "1,234" is one thousand in one country and one and a bit in another.
    @Test(arguments: ["1,234", "1.234", "1.234,56", "1,234.56", "1.2.3", "abc", "-5", "5\u{FE0F}\u{20E3}0"])
    func saysWhenItCannotReadALimit(text: String) {
        #expect(TypedLimit(text) == .unreadable)
    }
}
