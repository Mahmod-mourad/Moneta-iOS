import CoreGraphics
import Foundation
@testable import Receipts
import Testing

/// Totals that are easy to get wrong. The value may be in doubt, but a wrong one must never be called clear.
struct TotalTests {
    private let parser = ReceiptParser(calendar: ReceiptFixture.calendar)
    private let now = ReceiptFixture.date("2026-12-24") ?? .distantPast

    private func read(_ lines: [String]) -> ReceiptReading {
        parser.read(lines.enumerated().map { index, line in
            TextBlock(
                text: line,
                box: CGRect(
                    x: 0.1, y: Double(index) / Double(lines.count), width: 0.8, height: 0.7 / Double(lines.count)
                ),
                confidence: 1
            )
        }, now: now)
    }

    struct Case: CustomTestStringConvertible, Sendable {
        let name: String
        let lines: [String]
        /// Nil when nothing may be called clear.
        let first: String?
        var isClear = true
        var offers: [String] = []
        var testDescription: String { name }
    }

    @Test(arguments: [
        Case(name: "column header", lines: ["Item Qty Price Total", "Latte 1 5.50 5.50", "TOTAL 13.50"],
             first: "13.50"),
        Case(name: "header without a count", lines: ["Item Price Total", "Latte 5.50 5.50", "TOTAL 13.50"],
             first: "13.50"),
        Case(name: "Arabic header", lines: ["الصنف الكمية السعر الإجمالي", "شاي 1 5.50 5.50", "الإجمالي 13.50"],
             first: "13.50"),
        Case(name: "with tax", lines: ["Total 47.75", "VAT 5% 2.39", "Total incl. VAT 50.14"], first: "50.14"),
        Case(name: "with tax, Arabic", lines: ["تمر 35.75", "الإجمالي شامل الضريبة 50.14"], first: "50.14"),
        Case(name: "with tax, German", lines: ["Kaffee 3,50", "Gesamt inkl. MwSt 13,50"], first: "13.50"),
        Case(name: "without tax", lines: ["Total excl. VAT 47.75", "Total 50.14"], first: "50.14"),
        Case(name: "net total", lines: ["Total 100.00", "Service 12.00", "VAT 15.68", "Net Total 127.68"],
             first: "127.68"),
        Case(name: "how many", lines: ["Total Qty: 5", "Total Amount 120.00"], first: "120.00"),
        Case(name: "a whole number and an amount", lines: ["Total 5", "Total 120.00"], first: "120.00"),
        Case(name: "savings", lines: ["Total savings 3.00", "Total discounts 1.00", "Total 9.00"], first: "9.00"),
        Case(name: "a count after the amount", lines: ["45.00  الإجمالي (3)"], first: "45.00"),
        Case(name: "Arabic comma", lines: ["الإجمالي ١٢٣٤،٥٠"], first: "1234.50"),
        Case(name: "Swiss mark", lines: ["Total 1\u{2019}234.50"], first: "1234.50"),
        Case(name: "German end sum", lines: ["Summe 47,75", "MwSt 19% 2,39", "Endsumme 50,14"], first: "50.14"),
        Case(name: "German bill", lines: ["Summe 47,75", "Service 2,39", "Rechnungsbetrag 50,14"], first: "50.14"),
        Case(name: "weight", lines: ["Total weight 1.25 kg", "Amount 15.00"], first: "15.00"),
        Case(name: "fuel", lines: ["Total litres 30.50", "Amount EUR 45.00"], first: "45.00"),
        Case(name: "paid by card", lines: ["TOTAL 13.50", "VISA 13.50", "Cash 20.00", "Change 6.50"], first: "13.50")
    ]) func theTotalIsFoundClearly(test: Case) {
        let totals = read(test.lines).totals
        #expect(totals.first?.value == test.first.flatMap { Decimal(string: $0) }, "\(totals)")
        #expect(totals.first?.certainty == .high, "\(totals)")
    }

    @Test(arguments: [
        Case(name: "refund", lines: ["TOTAL -10.66", "VISA ****1234"], first: nil),
        Case(name: "refund with a minus sign", lines: ["TOTAL \u{2212}10.66", "VISA ****1234"], first: nil),
        Case(name: "refund, currency behind the minus", lines: ["TOTAL -$10.66"], first: nil),
        Case(name: "refund, euro", lines: ["Total -€10.66"], first: nil),
        Case(name: "refund, minus behind", lines: ["SUMME EUR 10,66-"], first: nil),
        Case(name: "refund in brackets", lines: ["TOTAL (10.66)"], first: nil),
        Case(name: "refund, Arabic", lines: ["الإجمالي ١٠٫٦٦-"], first: nil),
        Case(name: "a dash or a minus", lines: ["TOTAL - 10.66"], first: "10.66"),
        Case(name: "voucher", lines: ["Total 100.00", "Voucher -10.00", "To pay 90.00"], first: "90.00",
             offers: ["100.00"]),
        Case(name: "amount to pay", lines: ["Total 100.00", "Voucher -10.00", "Amount to pay 90.00"], first: "90.00"),
        Case(name: "discount, Arabic", lines: ["الإجمالي 100.00", "خصم 10.00", "المطلوب 90.00"], first: "90.00"),
        Case(name: "a word nobody knows", lines: ["Total 100.00", "Loyalty 10.00", "Remaining 90.00"],
             first: "100.00", offers: ["90.00"]),
        Case(name: "voucher and no last line", lines: ["Grand total 100.00", "Voucher -10.00"], first: "100.00"),
        Case(name: "empty tip", lines: ["TOTAL ____", "AUTH CODE 012345"], first: nil),
        Case(name: "word over a code", lines: ["TOTAL", "TRN 100.00 AB"], first: nil),
        Case(name: "discount after it", lines: ["Total 100.00", "Discount 10.00", "Net 90.00"],
             first: "100.00", offers: ["90.00"]),
        Case(name: "smaller at the end", lines: ["Total 100.00", "Grand total 90.00"],
             first: "90.00", offers: ["100.00"]),
        Case(name: "two totals", lines: ["Total 50.14", "Total 60.00"], first: "60.00", offers: ["50.14"]),
        Case(name: "space for thousands", lines: ["SUMME EUR 1 234,50"], first: "1234.50", offers: ["234.50"]),
        Case(name: "a space after the mark", lines: ["Total 1, 234.50"], first: "1234.50", offers: ["234.50"]),
        Case(name: "two currencies", lines: ["TOTAL EUR 10.66 / BGN 20.85"], first: "20.85", offers: ["10.66"])
    ]) func whatIsInDoubtIsNeverCalledClear(test: Case) {
        let totals = read(test.lines).totals
        #expect(totals.allSatisfy { $0.certainty != .high }, "\(totals)")
        if let first = test.first { #expect(totals.first?.value == Decimal(string: first), "\(totals)") }
        for other in test.offers { #expect(totals.contains { $0.value == Decimal(string: other) }, "\(totals)") }
    }

    @Test func theCurrencyOfTheTotalWins() {
        let reading = read(["Rate USD 13.65", "Total AED 50.14"])
        #expect(reading.currencies.first?.value == .aed)
        #expect(reading.currencies.first { $0.value == .usd }?.certainty != .high)
        let apart = read(["USD 13.65", "AED 50.14"])
        #expect(apart.currencies.allSatisfy { $0.certainty != .high })
    }

    /// Both names are on the paper, and "bar" is a German word for cash only next to an amount.
    @Test func aBarCanBeAShop() {
        #expect(read(["Bar Italia", "Via Roma 1", "Total 5.00"]).merchants.first?.value == "Bar Italia")
    }

    @Test(arguments: [-6.0, -3, 3, 6]) func aTiltedPhotoKeepsItsLines(degrees: Double) throws {
        let cafe = try #require(ReceiptFixture.all.first)
        let size = CGSize(width: 1000, height: 1800)
        let angle = degrees * .pi / 180
        let quads = cafe.blocks.map { TextQuad(turning: $0.box, by: angle, in: size) }
        let lines = TextQuad.upright(quads, in: size)
        let blocks = zip(cafe.blocks, zip(quads, lines)).map { block, places in
            TextBlock(text: block.text, box: places.0.bounds, line: places.1, confidence: 1)
        }
        let totals = parser.read(blocks, now: now).totals
        #expect(totals.first?.value == Decimal(string: "10.66"), "\(totals)")
        #expect(totals.first?.certainty == .high)
    }
}

private extension TextQuad {
    /// A straight box after the picture was turned around its middle.
    init(turning box: CGRect, by angle: Double, in size: CGSize) {
        func turn(_ across: Double, _ down: Double) -> CGPoint {
            let (dx, dy) = ((across - 0.5) * size.width, (down - 0.5) * size.height)
            return CGPoint(
                x: (dx * cos(angle) - dy * sin(angle)) / size.width + 0.5,
                y: (dx * sin(angle) + dy * cos(angle)) / size.height + 0.5
            )
        }
        self.init(
            topLeft: turn(box.minX, box.minY), topRight: turn(box.maxX, box.minY),
            bottomLeft: turn(box.minX, box.maxY), bottomRight: turn(box.maxX, box.maxY)
        )
    }
}
