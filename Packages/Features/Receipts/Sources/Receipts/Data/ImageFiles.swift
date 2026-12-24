import Core
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Makes pictures smaller while they are decoded, so that a 48 megapixel photo is never in memory at full size.
struct ImagePreparer: ImagePreparing {
    /// Enough to read the small print of a long receipt.
    static let longestSide = 2400
    /// A small file can claim to be a huge picture.
    private static let mostPixels = 200_000_000

    @concurrent
    func prepare(_ data: Data) async throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, Self.uncached),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int,
              width > 0, height > 0, width <= Self.mostPixels / height,
              let image = Self.thumbnail(source, pixels: Self.longestSide)
        else { throw ReceiptProblem.unreadableImage }
        let result = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw ReceiptProblem.unreadableImage }
        // Only the pixels are written. The place and the time of the photo are not copied.
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw ReceiptProblem.unreadableImage }
        return result as Data
    }

    static var uncached: CFDictionary { [kCGImageSourceShouldCache: false] as CFDictionary }

    /// Upright: the camera only writes down how the phone was held.
    static func thumbnail(_ source: CGImageSource, pixels: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: pixels
        ] as CFDictionary)
    }

    static func image(_ jpeg: Data, pixels: Int) -> CGImage? {
        CGImageSourceCreateWithData(jpeg as CFData, uncached).flatMap { thumbnail($0, pixels: pixels) }
    }
}

/// One file per receipt, unreadable while the phone is locked and never in a backup.
struct ReceiptFiles: Sendable {
    let folder: URL

    func write(_ jpeg: Data, id: UUID) throws {
        var folder = folder
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try folder.setResourceValues(values)
        try jpeg.write(to: url(id), options: [.atomic, .completeFileProtection])
    }

    func image(_ id: UUID, pixels: Int) throws -> CGImage {
        guard let source = CGImageSourceCreateWithURL(url(id) as CFURL, ImagePreparer.uncached),
              let image = ImagePreparer.thumbnail(source, pixels: pixels)
        else { throw ReceiptProblem.unreadableImage }
        return image
    }

    /// A file that is already gone is fine.
    func delete(_ id: UUID) throws {
        do {
            try FileManager.default.removeItem(at: url(id))
        } catch CocoaError.fileNoSuchFile {
            return
        }
    }

    /// Pictures that no receipt points to, after the app was stopped in the middle of a change.
    func deleteAll(except ids: Set<UUID>) {
        let keep = Set(ids.map { url($0).lastPathComponent })
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        for file in files where !keep.contains(file.lastPathComponent) {
            do {
                try FileManager.default.removeItem(at: file)
            } catch {
                AppLogger.make(category: "receipts").error("A picture without a receipt could not be removed")
            }
        }
    }

    private func url(_ id: UUID) -> URL { folder.appending(path: "\(id.uuidString).jpg") }
}
