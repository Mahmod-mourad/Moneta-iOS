import Foundation
import Testing
@testable import Core

struct DateFormattingTests {
    // 2026-12-21 00:00:00 UTC
    let date = Date(timeIntervalSince1970: 1_797_811_200)
    let utc = TimeZone.gmt

    @Test func englishAbbreviated() {
        let text = DateFormatting.string(from: date, locale: Locale(identifier: "en_US"), timeZone: utc)
        #expect(text == "Dec 21, 2026")
    }

    @Test func timeZoneChangesTheDay() {
        let losAngeles = TimeZone(identifier: "America/Los_Angeles") ?? .gmt
        let text = DateFormatting.string(from: date, locale: Locale(identifier: "en_US"), timeZone: losAngeles)
        #expect(text == "Dec 20, 2026")
    }

    @Test func arabicUsesArabicMonthName() {
        let text = DateFormatting.string(from: date, locale: Locale(identifier: "ar_EG"), timeZone: utc)
        #expect(text.contains("ديسمبر"))
    }
}
