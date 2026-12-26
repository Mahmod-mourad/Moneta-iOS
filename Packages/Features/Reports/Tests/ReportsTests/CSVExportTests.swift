import Core
import Foundation
@testable import Reports
import Testing

@Suite("The table for a spreadsheet")
struct CSVExportTests {
    private func line(shop: String, amount: String = "-4.50") -> String {
        let text = CSVExport.text([Fixtures.entry("2026-11-02 23:30", amount, shop: shop)], calendar: Fixtures.cairo)
        return String(text.dropFirst("Date,Merchant,Category,Amount,Currency\r\n".count))
    }

    @Test(arguments: [
        ("Blue Bottle", "Blue Bottle"), ("Smith, Sons", "\"Smith, Sons\""), ("The \"Best\"", "\"The \"\"Best\"\"\""),
        ("مطعم أبو علي، القاهرة", "مطعم أبو علي، القاهرة"), ("Two\nlines", "Two lines"),
        ("", ""), ("Cafe;=1+1", "Cafe =1+1"), ("Cafe\t@x", "Cafe @x")
    ])
    func namesAreQuotedWhenTheyNeedIt(shop: String, field: String) {
        #expect(line(shop: shop) == "2026-11-02,\(field),Dining,-4.5,EUR\r\n")
    }

    @Test(arguments: [
        "=1+1", "+1", "-1", "@SUM(A1)", "\t=1", "\u{200F}=1", "\u{FEFF}=1", "＝1+1", "＠x",
        "\u{200F} =1", "\u{FEFF}\u{00A0}=1", "\u{034F}=1", "\u{FE0F}=1", "\u{3164}=1", "\u{115F}=1",
        "\u{2028}=1", "\u{2029}=1",
        "﹦1", "﹢1", "﹣1", "﹫x"
    ])
    func aNameIsNeverAFormula(shop: String) {
        #expect(line(shop: shop).contains(",'\(shop.trimmingCharacters(in: .whitespaces)),"))
    }

    @Test func anAmountStaysANumber() {
        #expect(line(shop: "Cafe", amount: "-1234567.89").contains(",-1234567.89,"))
    }

    @Test func withoutRowsOnlyTheHeaderIsLeft() {
        #expect(CSVExport.text([], calendar: Fixtures.cairo) == "Date,Merchant,Category,Amount,Currency\r\n")
    }
}
