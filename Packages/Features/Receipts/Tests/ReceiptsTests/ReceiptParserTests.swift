import Core
import Foundation
@testable import Receipts
import Testing

struct ReceiptParserTests {
    private let parser = ReceiptParser(calendar: ReceiptFixture.calendar)
    private let now = (ReceiptFixture.date("2026-12-24") ?? .distantPast).addingTimeInterval(20 * 3600)

    @Test(arguments: ReceiptFixture.all) func theFirstGuessIsRight(fixture: ReceiptFixture) {
        let reading = parser.read(fixture.blocks, now: now)
        #expect(reading.totals.first?.value == fixture.total.flatMap { Decimal(string: $0) }, "\(reading.totals)")
        #expect(reading.currencies.first?.value == fixture.currency)
        #expect(reading.dates.first?.value == fixture.date.flatMap(ReceiptFixture.date))
        #expect(reading.merchants.first?.value == fixture.merchant, "\(reading.merchants)")
    }

    @Test func aGuessWithoutItsWordIsNeverCertain() throws {
        let parking = try #require(ReceiptFixture.all.first { $0.name == "No word for the total" })
        #expect(parser.read(parking.blocks, now: now).totals.first?.certainty != .high)
        let cafe = try #require(ReceiptFixture.all.first)
        #expect(parser.read(cafe.blocks, now: now).totals.first?.certainty == .high)
    }

    @Test func textThatIsHardToReadLowersEveryGuess() throws {
        let cafe = try #require(ReceiptFixture.all.first)
        let blurry = cafe.blocks.map { TextBlock(text: $0.text, box: $0.box, confidence: 0.3) }
        let reading = parser.read(blurry, now: now)
        #expect(reading.totals.first?.value == Decimal(string: "10.66"))
        #expect(reading.totals.first?.certainty == .low)
        #expect(reading.merchants.first?.certainty == .low)
    }

    @Test func otherAmountsStayAsChoices() throws {
        let grill = try #require(ReceiptFixture.all.first { $0.name == "Grand total after service" })
        let totals = parser.read(grill.blocks, now: now).totals
        #expect(totals.count == 3)
        #expect(totals.map(\.value).contains(62))
    }

    @Test func whatWasBoughtIsNotTheShop() throws {
        let cafe = try #require(ReceiptFixture.all.first)
        #expect(!parser.read(cafe.blocks, now: now).merchants.contains { $0.value.contains("Latte") })
    }

    @Test func aGuessKnowsWhereItIs() throws {
        let cafe = try #require(ReceiptFixture.all.first)
        let total = try #require(parser.read(cafe.blocks, now: now).totals.first)
        #expect(total.box.contains(CGPoint(x: 0.65, y: 7.2 / 9)))
    }

    @Test func leIsMoneyOnlyNextToANumber() {
        #expect(CurrencyReader.currencies(in: "Total: 250.00 LE") == [.egp])
        #expect(CurrencyReader.currencies(in: "Café Le Bistro").isEmpty)
    }

    @Test func nothingGivesNothing() {
        #expect(parser.read([], now: now) == ReceiptReading())
        #expect(parser.read([], now: now).isEmpty)
    }

    @Test func aLongTextIsReadInTime() {
        let blocks = (0..<3000).map { index in
            TextBlock(
                text: "9.99.99,99:99 11.11.2026 total \(index).00",
                box: CGRect(x: 0, y: Double(index) / 3000, width: 1, height: 0.0002), confidence: 1
            )
        }
        // The time this thread worked. On a clock, a busy computer would fail the test.
        let start = clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID)
        _ = parser.read(blocks, now: now)
        let seconds = Double(clock_gettime_nsec_np(CLOCK_THREAD_CPUTIME_ID) - start) / 1e9
        #expect(seconds < 5)
    }
}
