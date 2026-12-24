import CoreGraphics
import Foundation

/// A piece of text as it was found in the picture. The box is a part of the picture, 0 to 1, from the top left.
struct TextBlock: Equatable, Sendable {
    let text: String
    let box: CGRect
    /// How sure the recognizer is, 0 to 1.
    let confidence: Double
}

/// One line of the receipt. A name on the left and its amount on the right are found as two blocks.
struct ReceiptRow: Equatable, Sendable {
    let text: String
    let box: CGRect
    let confidence: Double

    /// Puts blocks at the same height together, top to bottom.
    static func rows(from blocks: [TextBlock]) -> [ReceiptRow] {
        var rows: [[TextBlock]] = []
        for block in blocks.sorted(by: { $0.box.midY < $1.box.midY }) {
            // Compared with the first block, so that a crooked photo does not chain all lines into one.
            if let first = rows.last?.first, isSameLine(first.box, block.box) {
                rows[rows.count - 1].append(block)
            } else {
                rows.append([block])
            }
        }
        return rows.map { row in
            let row = row.sorted { $0.box.minX < $1.box.minX }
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
            case 0x061C, 0x200E, 0x200F, 0x202A...0x202E, 0x2066...0x2069: continue
            default: result.append(scalar)
            }
        }
        return String(result)
    }

    /// Runs of digits with the marks between them, such as an amount, a date or a time.
    static func tokens(in text: String) -> [String] {
        text.matches(of: /[-+]?\d[\d.,'\/:%-]*/).map {
            String($0.output).replacing(/[.,'\/:-]+$/, with: "")
        }
    }
}
