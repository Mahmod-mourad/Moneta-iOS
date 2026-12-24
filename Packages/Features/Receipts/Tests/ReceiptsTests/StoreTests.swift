import Core
import CoreGraphics
import Foundation
import ImageIO
@testable import Receipts
import Testing
import UniformTypeIdentifiers

enum Pictures {
    /// A plain picture with a place written into it, as a phone would.
    static func jpeg(width: Int, height: Int, orientation: Int = 1) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let target = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(target, image, [
            kCGImagePropertyOrientation: orientation,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 30.04, kCGImagePropertyGPSLatitudeRef: "N"]
        ] as CFDictionary)
        #expect(CGImageDestinationFinalize(target))
        return data as Data
    }

    static func properties(_ data: Data) throws -> [CFString: Any] {
        let source = try #require(CGImageSourceCreateWithData(data as CFData, nil))
        return try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
    }
}

struct ImagePreparerTests {
    @Test func aPhotoIsMadeSmallerUprightAndLosesItsPlace() async throws {
        let photo = try Pictures.jpeg(width: 6000, height: 4000, orientation: 6)
        #expect(try Pictures.properties(photo)[kCGImagePropertyGPSDictionary] != nil)
        let kept = try Pictures.properties(try await ImagePreparer().prepare(photo))
        #expect(kept[kCGImagePropertyPixelWidth] as? Int == 2000)
        #expect(kept[kCGImagePropertyPixelHeight] as? Int == 3000)
        #expect(kept[kCGImagePropertyGPSDictionary] == nil)
    }

    @Test func aSmallPictureIsNotMadeLarger() async throws {
        let small = try Pictures.jpeg(width: 300, height: 200)
        let kept = try Pictures.properties(try await ImagePreparer().prepare(small))
        #expect(kept[kCGImagePropertyPixelWidth] as? Int == 300)
    }

    /// As the scanner cuts out a long one. 1,000 pixels across 48 letters is about what a phone shows them with.
    @Test func aLongReceiptStaysReadable() async throws {
        let kept = try Pictures.properties(try await ImagePreparer().prepare(Pictures.jpeg(width: 2000, height: 12000)))
        #expect(kept[kCGImagePropertyPixelWidth] as? Int == 1000)
        #expect(kept[kCGImagePropertyPixelHeight] as? Int == 6000)
    }

    @Test func whatIsNotAPictureIsRefused() async throws {
        let photo = try Pictures.jpeg(width: 300, height: 200)
        for data in [Data(), Data("Total 5.00".utf8), photo.prefix(40)] {
            await #expect(throws: ReceiptProblem.unreadableImage) { try await ImagePreparer().prepare(data) }
        }
    }
}

struct StoreTests {
    private let folder = URL.temporaryDirectory.appending(path: "ReceiptsTests-\(UUID().uuidString)")
    private var pictures: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "receipts").path)) ?? []).sorted()
    }

    init() throws { try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true) }

    private func receipt(_ transaction: String? = nil, age: TimeInterval = 0) -> Receipt {
        Receipt(
            id: UUID(), transactionID: transaction,
            details: ReceiptDetails(
                merchant: "Café", total: Money(amount: Decimal(string: "10.66") ?? 0, currency: .usd),
                date: Date(timeIntervalSince1970: 1_797_000_000)
            ),
            addedAt: Date(timeIntervalSince1970: 1_797_000_000 - age)
        )
    }

    @Test func receiptsAreThereAfterARestart() async throws {
        let (old, new) = (receipt("t1", age: 60), receipt())
        let first = LocalReceiptsRepository(folder: folder)
        let jpeg = try Pictures.jpeg(width: 800, height: 400)
        try await first.add(old, jpeg: jpeg)
        try await first.add(new, jpeg: jpeg)
        try await first.link(new.id, to: "t2")
        let again = LocalReceiptsRepository(folder: folder)
        var linked = new
        linked.transactionID = "t2"
        #expect(try await again.all() == [linked, old])
        #expect(try await again.image(old.id, pixels: 100).width == 100)
    }

    @Test func aDeletedReceiptTakesItsPictureWithIt() async throws {
        let store = LocalReceiptsRepository(folder: folder)
        let (first, second) = (receipt(), receipt())
        let jpeg = try Pictures.jpeg(width: 80, height: 40)
        try await store.add(first, jpeg: jpeg)
        try await store.add(second, jpeg: jpeg)
        try await store.delete(first.id)
        #expect(pictures == ["\(second.id.uuidString).jpg"])
        await #expect(throws: AppError.notFound) { try await store.delete(first.id) }
        await #expect(throws: ReceiptProblem.unreadableImage) { try await store.image(first.id, pixels: 10) }
        await store.erase()
        #expect(pictures.isEmpty)
        #expect(try await store.all().isEmpty)
    }

    /// The app was stopped between writing the picture and saving the row.
    @Test func aPictureWithoutARowIsRemovedAtTheNextStart() async throws {
        let kept = receipt()
        let store = LocalReceiptsRepository(folder: folder)
        try await store.add(kept, jpeg: try Pictures.jpeg(width: 80, height: 40))
        try ReceiptFiles(folder: folder.appending(path: "receipts")).write(Data([1]), id: UUID())
        #expect(pictures.count == 2)
        _ = try await LocalReceiptsRepository(folder: folder).all()
        #expect(pictures == ["\(kept.id.uuidString).jpg"])
    }

    /// It is the only copy, so it is not deleted as a cache would be.
    @Test func aDamagedStoreIsReportedAndLeftAlone() async throws {
        let file = folder.appending(path: "receipts.store")
        try Data("not a database".utf8).write(to: file)
        try ReceiptFiles(folder: folder.appending(path: "receipts")).write(Data([1]), id: UUID())
        let store = LocalReceiptsRepository(folder: folder)
        await #expect(throws: (any Error).self) { try await store.all() }
        #expect(try Data(contentsOf: file) == Data("not a database".utf8))
        #expect(pictures.count == 1)
    }

    @Test func picturesStayOutOfBackups() async throws {
        let store = LocalReceiptsRepository(folder: folder)
        try await store.add(receipt(), jpeg: try Pictures.jpeg(width: 80, height: 40))
        let values = try folder.appending(path: "receipts").resourceValues(forKeys: [.isExcludedFromBackupKey])
        #expect(values.isExcludedFromBackup == true)
    }
}
