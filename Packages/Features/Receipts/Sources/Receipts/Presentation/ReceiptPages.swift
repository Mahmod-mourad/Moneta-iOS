import UIKit

/// What the scanner of the system hands over. A long receipt is scanned in parts. They become one picture, or the part with the total could be lost.
enum ReceiptPages {
    @concurrent
    static func jpeg(_ pages: [UIImage]) async throws -> Data {
        let width = pages.map(\.size.width).max() ?? 0
        let heights = pages.map { $0.size.height * width / max($0.size.width, 1) }
        let height = heights.reduce(0, +)
        guard width > 0, height > 0 else { throw ReceiptProblem.unreadableImage }
        let share = min(1, (ImagePreparer.keptPixels / (width * height)).squareRoot())
        let format = UIGraphicsImageRendererFormat()
        (format.scale, format.opaque) = (1, true)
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
