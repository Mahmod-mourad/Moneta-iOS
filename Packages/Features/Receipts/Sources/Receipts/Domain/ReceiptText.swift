import CoreGraphics
import Foundation

/// A piece of text as it was found in the picture. Places are parts of the picture, 0 to 1, from the top left.
struct TextBlock: Equatable, Sendable {
    let text: String
    let box: CGRect
    /// Where it would be if the photo were straight.
    let line: CGRect
    /// How sure the recognizer is, 0 to 1.
    let confidence: Double

    init(text: String, box: CGRect, line: CGRect? = nil, confidence: Double) {
        self.text = text
        self.box = box
        self.line = line ?? box
        self.confidence = confidence
    }
}

/// The four corners of a piece of text, which is not upright when the photo was taken at an angle.
struct TextQuad: Equatable, Sendable {
    let topLeft: CGPoint
    let topRight: CGPoint
    let bottomLeft: CGPoint
    let bottomRight: CGPoint

    private var corners: [CGPoint] { [topLeft, topRight, bottomLeft, bottomRight] }

    var bounds: CGRect {
        corners.dropFirst().reduce(CGRect(origin: topLeft, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
    }

    /// Turns the page straight: a tilt of 4 degrees is enough to put the total next to the amount of another line.
    ///
    /// - Parameter size: The picture in pixels. Angles are only right when both sides are measured alike.
    static func upright(_ quads: [TextQuad], in size: CGSize) -> [CGRect] {
        func pixels(_ point: CGPoint) -> CGPoint { CGPoint(x: point.x * size.width, y: point.y * size.height) }
        func distance(_ first: CGPoint, _ second: CGPoint) -> Double { hypot(second.x - first.x, second.y - first.y) }
        // The middle one, so that a few badly found pieces do not turn the page.
        let angles = quads.map { quad in
            let (left, right) = (pixels(quad.topLeft), pixels(quad.topRight))
            return atan2(right.y - left.y, right.x - left.x)
        }.sorted()
        let angle = angles.isEmpty ? 0 : angles[angles.count / 2]
        return quads.map { quad in
            let corners = quad.corners.map(pixels)
            let across = corners.map(\.x).reduce(0, +) / 4
            let down = corners.map(\.y).reduce(0, +) / 4
            let width = distance(corners[0], corners[1]) / size.width
            let height = distance(corners[0], corners[2]) / size.height
            return CGRect(
                x: (across * cos(angle) + down * sin(angle)) / size.width - width / 2,
                y: (down * cos(angle) - across * sin(angle)) / size.height - height / 2, width: width, height: height
            )
        }
    }
}

/// One line of the receipt. A name on the left and its amount on the right are found as two blocks.
struct ReceiptRow: Equatable, Sendable {
    let text: String
    let box: CGRect
    let confidence: Double

    /// Puts blocks at the same height together, top to bottom.
    static func rows(from blocks: [TextBlock]) -> [ReceiptRow] {
        var rows: [[TextBlock]] = []
        for block in blocks.sorted(by: { $0.line.midY < $1.line.midY }) {
            // Compared with the first block, so that a crooked photo does not chain all lines into one.
            if let first = rows.last?.first, isSameLine(first.line, block.line) {
                rows[rows.count - 1].append(block)
            } else {
                rows.append([block])
            }
        }
        return rows.map { row in
            let row = row.sorted { $0.line.minX < $1.line.minX }
            return ReceiptRow(
                text: row.map { DigitText.normalized($0.text) }.joined(separator: "  "),
                box: row.dropFirst().reduce(row[0].box) { $0.union($1.box) },
                confidence: row.map(\.confidence).min() ?? 0
            )
        }
    }

    private static func isSameLine(_ first: CGRect, _ second: CGRect) -> Bool {
        let shared = min(first.maxY, second.maxY) - max(first.minY, second.minY)
        return shared > 0.5 * min(first.height, second.height)
    }
}

enum DigitText {
    /// Arabic and Persian digits and separators as ASCII, without the invisible marks that turn text around.
    static func normalized(_ text: String) -> String {
        var result = String.UnicodeScalarView()
        for scalar in text.unicodeScalars {
            switch scalar.value {
            case 0x0660...0x0669: result.append(Unicode.Scalar(UInt8(scalar.value - 0x0660 + 48)))
            case 0x06F0...0x06F9: result.append(Unicode.Scalar(UInt8(scalar.value - 0x06F0 + 48)))
            case 0x066B: result.append(".")
            case 0x066C: result.append(",")
            case 0x00A0, 0x202F: result.append(" ")
            case 0x2019: result.append("'")
            case 0x2011, 0x2212: result.append("-")
            default: if !turnsText(scalar) { result.append(scalar) }
            }
        }
        // "90,-" is a usual way to write 90.00 in German.
        let text = String(result).replacing(/(\d)[.,][-\u{2013}\u{2014}]{1,2}(?!\d)/) { "\($0.output.1).00" }
        // The Arabic comma is also read in the place of the decimal mark. After a word it stays a comma.
        return text.replacing(/(\d)\u{060C}(\d)/) { "\($0.output.1).\($0.output.2)" }
    }

    /// Marks that make text read in another direction than it is stored in.
    static func turnsText(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: true
        default: false
        }
    }

    /// Money back: `-5.00`, `-$ 5.00`, `5.00-`, `5.00 EUR -` or `(5.00)`. Only in a line with one amount: in
    /// `45.00 ($48.90)` and `45.00 - VISA` the marks mean something else. Text must be normalized first.
    static func isNegative(_ text: String) -> Bool {
        // "-€10.66 (-$12.00)" is one amount in two currencies.
        let outside = text.replacing(/\([^()]*\)/, with: " ")
        let text = outside.contains(where: \.isNumber) ? outside : text
        let withCents = text.matches(of: /\d[.,]\d{1,2}(?!\d)/).count
        guard withCents == 1 || (withCents == 0 && tokens(in: text).count == 1) else { return false }
        let isLed = text.contains(/(?:^|[\s:])[-\u{2013}\u{2014}](?:(?:\p{Sc}|\p{L}{1,3}(?:\.\p{L}{1,2})*\.?)\s?)?\d/)
        // "$-5.00" and "EUR-5,00". Other letters before the mark are a name, as in "No-5".
        let isInside = text.firstMatch(of: /(?:^|[\s:])(?<name>\p{L}{1,3}|\P{N}{0,12}\p{Sc})\s?[-\u{2013}\u{2014}]\d/)
            .map { !CurrencyReader.currencies(in: String($0.name)).isEmpty } ?? false
        let mark = /\d(?<currency>[^\d\-\u{2013}\u{2014}()]{0,6})[-\u{2013}\u{2014}](?<rest>\D{0,6})$/
        let isTrailed = text.firstMatch(of: mark).map { isCurrency($0.currency) && isCurrency($0.rest) } ?? false
        return isLed || isInside || isTrailed || text.contains(/\(\s*\P{N}{0,4}\d[\d.,']*\s*\P{N}{0,4}\)/)
    }

    /// "Total - 5.00" can be a dash or a minus.
    static func mayBeNegative(_ text: String) -> Bool {
        text.contains(/[-\u{2013}\u{2014}]\s+(?:\p{Sc}|\p{L}{1,3}(?:\.\p{L}{1,2})*\.?)?\s?\d/)
    }

    private static func isCurrency(_ text: Substring) -> Bool {
        !text.contains(where: \.isLetter) || !CurrencyReader.currencies(in: String(text)).isEmpty
    }

    /// Runs of digits with the marks between them, such as an amount, a date or a time.
    static func tokens(in text: String) -> [String] {
        text.matches(of: /[-+]?\d[\d.,'\/:%-]*/).map {
            String($0.output).replacing(/[.,'\/:-]+$/, with: "")
        }
    }
}
