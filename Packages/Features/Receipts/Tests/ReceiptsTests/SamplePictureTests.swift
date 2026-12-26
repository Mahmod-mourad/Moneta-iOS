import Core
import Foundation
@testable import Receipts
import Testing

/// The real recognition on the pictures in `docs/samples`. They are drawn and not photographed, so this shows that the
/// parts work together. It does not say how well real receipts are read.
struct SamplePictureTests {
    private static let folder = URL(filePath: #filePath)
        .deletingLastPathComponent().appending(path: "../../../../../docs/samples").standardized

    private func read(_ name: String) async throws -> ReceiptReading {
        let now = try #require(ReceiptFixture.date("2026-12-24"))
        let read = ReadReceiptUseCase(
            images: ImagePreparer(), recognizer: VisionTextRecognizer(),
            parser: ReceiptParser(calendar: ReceiptFixture.calendar), now: { now }
        )
        let picture = try Data(contentsOf: Self.folder.appending(path: "\(name).jpg"))
        return try await read.execute(picture).reading
    }

    @Test(arguments: [
        ("receipt-cafe-usd", "10.66", Currency.usd, "2026-12-21"),
        ("receipt-markt-eur", "1008.67", .eur, "2026-12-05"),
        ("receipt-restaurant-ar", "86.07", .egp, "2026-12-03")
    ])
    func aSampleIsRead(name: String, total: String, currency: Currency, date: String) async throws {
        let reading = try await read(name)
        #expect(reading.totals.first?.value == Decimal(string: total))
        #expect(reading.currencies.first?.value == currency)
        #expect(reading.dates.first?.value == ReceiptFixture.date(date))
    }

    /// Too blurry to be read. It may guess, but it must never sound sure.
    @Test func aBlurryPictureIsNeverSure() async throws {
        let reading = try await read("receipt-blurry-aed")
        #expect(reading.totals.allSatisfy { $0.value == Decimal(string: "50.14") || $0.certainty == .low })
        #expect(reading.dates.allSatisfy { $0.certainty != .high })
    }

    @Test func aCardWithoutAnAmountIsNotTakenForAReceipt() async throws {
        #expect(try await read("not-a-receipt").isEmpty)
    }
}
