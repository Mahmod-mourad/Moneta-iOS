import Core
import CoreGraphics
import Foundation
import ImageIO
@testable import Receipts
import Testing
import UIKit
import UniformTypeIdentifiers

extension URL {
    /// An empty folder, as each person has one.
    static func newFolder() -> URL {
        let folder = URL.temporaryDirectory.appending(path: "ReceiptsTests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }
}

enum Pictures {
    /// A plain picture with a place written into it, as a phone would.
    static func jpeg(width: Int, height: Int, orientation: Int = 1) throws -> Data {
        try file(.jpeg, width: width, height: height, orientation: orientation)
    }

    static func png(width: Int, height: Int) throws -> Data { try file(.png, width: width, height: height) }

    private static func file(_ type: UTType, width: Int, height: Int, orientation: Int = 1) throws -> Data {
        let context = try #require(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ))
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        let image = try #require(context.makeImage())
        let data = NSMutableData()
        let target = try #require(CGImageDestinationCreateWithData(data, type.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(target, image, [
            kCGImagePropertyOrientation: orientation,
            kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 30.04, kCGImagePropertyGPSLatitudeRef: "N"]
        ] as CFDictionary)
        #expect(CGImageDestinationFinalize(target))
        return data as Data
    }

    /// As the scanner has it, every pixel in memory.
    @MainActor static func decoded(width: Int, height: Int) -> UIImage {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (1, true)
        let size = CGSize(width: width, height: height)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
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

    /// The total is on the second part.
    @Test func allScannedPagesBecomeOnePicture() async throws {
        func page(_ width: Int, _ height: Int) throws -> UIImage {
            try #require(UIImage(data: Pictures.jpeg(width: width, height: height)))
        }
        func pages(_ images: [UIImage]) -> ScannedPages { ScannedPages(count: images.count) { images[$0] } }
        let both = try Pictures.properties(try await ReceiptPages.jpeg(pages([page(1000, 1500), page(500, 1000)])))
        #expect(both[kCGImagePropertyPixelWidth] as? Int == 1000)
        #expect(both[kCGImagePropertyPixelHeight] as? Int == 3500)
        let six = Array(repeating: try page(1500, 2000), count: 6)
        let many = try Pictures.properties(try await ReceiptPages.jpeg(pages(six)))
        let pixels = (many[kCGImagePropertyPixelWidth] as? Int ?? 0) * (many[kCGImagePropertyPixelHeight] as? Int ?? 0)
        #expect((5_900_000...6_050_000).contains(pixels))
        await #expect(throws: ReceiptProblem.unreadableImage) { try await ReceiptPages.jpeg(pages([])) }
    }

    @Test func whatIsNotAPictureIsRefused() async throws {
        let photo = try Pictures.jpeg(width: 300, height: 200)
        for data in [Data(), Data("Total 5.00".utf8), photo.prefix(40)] {
            await #expect(throws: ReceiptProblem.unreadableImage) { try await ImagePreparer().prepare(data) }
        }
    }
}

struct StoreTests {
    private let folder = URL.newFolder()
    private var pictures: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "receipts").path)) ?? []).sorted()
    }

    private func receipt(_ transaction: String? = nil, age: TimeInterval = 0) -> Receipt {
        Receipt(
            id: UUID(), transactionID: transaction,
            details: ReceiptDetails(
                merchant: "Café", total: Money(amount: Decimal(string: "10.66") ?? 0, currency: .usd),
                day: ReceiptDay("2026-12-11")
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

    /// In memory only it would look kept and be gone at the next start.
    @Test func withoutAFolderNothingIsKeptAndThatIsSaid() async throws {
        let store = LocalReceiptsRepository(folder: nil)
        let jpeg = try Pictures.jpeg(width: 80, height: 40)
        await #expect(throws: ReceiptProblem.nowhereToKeep) { try await store.add(receipt(), jpeg: jpeg) }
        #expect(try await store.all().isEmpty)
    }

    @Test func everythingIsErasedAlsoWhenItWasNeverOpened() async throws {
        try await LocalReceiptsRepository(folder: folder).add(receipt(), jpeg: Pictures.jpeg(width: 80, height: 40))
        await LocalReceiptsRepository(folder: folder).erase()
        #expect(pictures.isEmpty)
        #expect(try await LocalReceiptsRepository(folder: folder).all().isEmpty)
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
