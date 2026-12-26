import UIKit

/// Puts lines of text on A4 pages from top to bottom, and starts a new page when one is full.
public final class PDFPage {
    public struct Cell {
        let text: String
        /// Parts of the width between the margins.
        let from: CGFloat
        let to: CGFloat
        var isAtEnd: Bool

        public init(text: String, from: CGFloat, to: CGFloat, isAtEnd: Bool = false) {
            self.text = text
            self.from = from
            self.to = to
            self.isAtEnd = isAtEnd
        }
    }

    public static let size = CGRect(x: 0, y: 0, width: 595, height: 842)
    private static let margin: CGFloat = 40
    /// Between the margins.
    public static let width = size.width - 2 * margin
    private static let gap: CGFloat = 6
    private let context: UIGraphicsPDFRendererContext
    private let isRightToLeft: Bool
    private let locale: Locale
    private var top: CGFloat = 0
    private var number = 0

    public init(_ context: UIGraphicsPDFRendererContext, locale: Locale) {
        self.context = context
        self.locale = locale
        isRightToLeft = locale.language.characterDirection == .rightToLeft
        startPage()
    }

    private func startPage() {
        context.beginPage()
        number += 1
        top = Self.size.height - Self.margin + 8
        let text = number.formatted(.number.locale(locale))
        draw([Cell(text: text, from: 0, to: 1, isAtEnd: true)], font: .systemFont(ofSize: 8), height: 12)
        top = Self.margin
    }

    /// Text that may take several lines.
    public func paragraph(_ text: String, font: UIFont, space: CGFloat = 6) {
        let width = Self.width
        let attributed = NSAttributedString(string: text, attributes: attributes(font, atEnd: false, wraps: true))
        let bounds = attributed.boundingRect(
            with: CGSize(width: width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin, context: nil
        )
        makeRoom(bounds.height)
        attributed.draw(in: CGRect(x: Self.margin, y: top, width: width, height: ceil(bounds.height)))
        top += ceil(bounds.height) + space
    }

    /// One line of a table. A text that does not fit is cut with "…". On a new page `header` is
    /// repeated first.
    public func row(_ cells: [Cell], font: UIFont, header: [Cell]? = nil) {
        let height = ceil(font.lineHeight) + 4
        if makeRoom(height), let header { row(header, font: .boldSystemFont(ofSize: font.pointSize)) }
        draw(cells, font: font, height: height)
        top += height
    }

    public func space(_ height: CGFloat) { top += height }

    /// Starts a new page when less than this is left.
    public func keepTogether(_ height: CGFloat) { makeRoom(height) }

    /// `draw` gets the context with its origin at the top left of the picture.
    public func picture(height: CGFloat, draw: (CGContext) -> Void) {
        makeRoom(height)
        context.cgContext.saveGState()
        context.cgContext.translateBy(x: Self.margin, y: top)
        draw(context.cgContext)
        context.cgContext.restoreGState()
        top += height
    }

    @discardableResult
    private func makeRoom(_ height: CGFloat) -> Bool {
        guard top + height > Self.size.height - Self.margin else { return false }
        startPage()
        return true
    }

    private func draw(_ cells: [Cell], font: UIFont, height: CGFloat) {
        let width = Self.width
        for cell in cells {
            let start = isRightToLeft ? 1 - cell.to : cell.from
            let frame = CGRect(
                x: Self.margin + start * width + (isRightToLeft ? Self.gap : 0), y: top,
                width: (cell.to - cell.from) * width - Self.gap, height: height
            )
            // A line break inside a name would hide the rest of it.
            let line = cell.text.components(separatedBy: .newlines).joined(separator: " ")
            // In the direction of its own first letter, so that "7 Eleven" keeps its order on an Arabic page. Direction
            // marks would do the same, but they split off the last character when the text is copied.
            let look = attributes(font, atEnd: cell.isAtEnd, wraps: false)
            NSAttributedString(string: line, attributes: look).draw(in: frame)
        }
    }

    private func attributes(_ font: UIFont, atEnd: Bool, wraps: Bool) -> [NSAttributedString.Key: Any] {
        let style = NSMutableParagraphStyle()
        style.baseWritingDirection = wraps ? (isRightToLeft ? .rightToLeft : .leftToRight) : .natural
        style.alignment = atEnd == isRightToLeft ? .left : .right
        style.lineBreakMode = wraps ? .byWordWrapping : .byTruncatingTail
        return [.font: Self.searchable(font), .paragraphStyle: style, .foregroundColor: UIColor.black]
    }

    /// Arabic letters come from Geeza Pro. The system's Arabic font looks right on the page, but what a PDF keeps of its
    /// letters cannot be searched or copied.
    private static func searchable(_ font: UIFont) -> UIFont {
        let isBold = font.fontDescriptor.symbolicTraits.contains(.traitBold)
        let arabic = UIFontDescriptor(name: isBold ? "GeezaPro-Bold" : "GeezaPro", size: font.pointSize)
        return UIFont(
            descriptor: font.fontDescriptor.addingAttributes([.cascadeList: [arabic]]), size: font.pointSize
        )
    }
}
