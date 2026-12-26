import Core
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Makes pictures smaller while they are decoded, so that a 48 megapixel photo is never in memory at full size.
struct ImagePreparer: ImagePreparing {
    /// Counted together and not as the longest side: a receipt six times as long as it is wide would be 400 pixels
    /// wide then, which is too few to read, and this is the only copy.
    static let keptPixels = 6_000_000.0
    /// More than any kept picture has, for when it is shown as it is.
    static let fullSize = 100_000
    /// A small file can claim to be a huge picture.
    private static let mostPixels = 200_000_000

    @concurrent
    func prepare(_ data: Data) async throws -> Data {
        guard let source = CGImageSourceCreateWithData(data as CFData, Self.uncached),
              let size = Self.size(source), Int(size.width) <= Self.mostPixels / Int(size.height),
              let image = Self.thumbnail(source, pixels: Self.longestSide(of: size))
        else { throw ReceiptProblem.unreadableImage }
        let result = NSMutableData()
        guard let target = CGImageDestinationCreateWithData(result, UTType.jpeg.identifier as CFString, 1, nil)
        else { throw ReceiptProblem.unreadableImage }
        // Only the pixels are written. The place and the time of the photo are not copied.
        CGImageDestinationAddImage(target, image, [kCGImageDestinationLossyCompressionQuality: 0.7] as CFDictionary)
        guard CGImageDestinationFinalize(target) else { throw ReceiptProblem.unreadableImage }
        return result as Data
    }

    private static func longestSide(of size: CGSize) -> Int {
        let share = min(1, (keptPixels / (size.width * size.height)).squareRoot())
        return max(1, Int(max(size.width, size.height) * share))
    }

    /// As it is stored, so width and height may be the other way round on the screen.
    private static func size(_ source: CGImageSource) -> CGSize? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, width > 0,
              let height = properties[kCGImagePropertyPixelHeight] as? Int, height > 0 else { return nil }
        return CGSize(width: width, height: height)
    }

    static func size(_ jpeg: Data) -> CGSize? {
        CGImageSourceCreateWithData(jpeg as CFData, uncached).flatMap(size)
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
