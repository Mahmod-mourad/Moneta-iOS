import UIKit

/// The pages of the system's scanner, handed over one at a time: a long scan in full would fill the memory.
struct ScannedPages: Sendable {
    let count: Int
    let page: @MainActor @Sendable (Int) -> UIImage
}

/// A long receipt is scanned in parts. They become one picture, or the part with the total could be lost.
enum ReceiptPages {
    @concurrent
    static func jpeg(_ pages: ScannedPages) async throws -> Data {
        // Together at most twice what is kept, whatever their number.
        let share = 2 * ImagePreparer.keptPixels / Double(max(pages.count, 1))
        var small: [UIImage] = []
        for index in 0..<pages.count {
            try Task.checkCancellation()
            small.append(shrunk(await pages.page(index), to: share))
        }
        return try joined(small)
    }

    private static func shrunk(_ page: UIImage, to pixels: Double) -> UIImage {
        let share = (pixels / max(page.size.width * page.size.height, 1)).squareRoot()
        guard share < 1 else { return page }
        return autoreleasepool {
            let size = CGSize(width: page.size.width * share, height: page.size.height * share)
            return UIGraphicsImageRenderer(size: size, format: format).image { _ in
                page.draw(in: CGRect(origin: .zero, size: size))
            }
        }
    }

    private static var format: UIGraphicsImageRendererFormat {
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (1, true)
        return format
    }

    private static func joined(_ pages: [UIImage]) throws -> Data {
        let width = pages.map(\.size.width).max() ?? 0
        let heights = pages.map { $0.size.height * width / max($0.size.width, 1) }
        let height = heights.reduce(0, +)
        guard width > 0, height > 0 else { throw ReceiptProblem.unreadableImage }
        let share = min(1, (ImagePreparer.keptPixels / (width * height)).squareRoot())
        let size = CGSize(width: width * share, height: height * share)
        return UIGraphicsImageRenderer(size: size, format: format).jpegData(withCompressionQuality: 0.9) { _ in
            var top = 0.0
            for (page, height) in zip(pages, heights) {
                page.draw(in: CGRect(x: 0, y: top, width: size.width, height: height * share))
                top += height * share
            }
        }
    }
}
