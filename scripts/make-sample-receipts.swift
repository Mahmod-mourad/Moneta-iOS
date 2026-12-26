// Draws the receipts in docs/samples. They are made up: no shop, person or card in them is real.
// Run: swift scripts/make-sample-receipts.swift docs/samples
import AppKit
import CoreImage

struct Sample {
    let name: String
    var isRightToLeft = false
    var turn = 0.0
    var blur = 0.0
    let lines: [(left: String, right: String)]
}

let samples = [
    Sample(name: "receipt-cafe-usd", lines: [
        ("NORTHWIND COFFEE", ""), ("300 Webster St, Oakland", ""), ("12/21/2026  09:14", ""), ("", ""),
        ("Latte", "5.50"), ("Croissant", "4.25"), ("", ""), ("Subtotal", "9.75"), ("Tax", "0.91"),
        ("TOTAL", "$10.66"), ("", ""), ("Card ****1234", ""), ("Thank you!", "")
    ]),
    Sample(name: "receipt-markt-eur", turn: 3, lines: [
        ("Nordlicht Markt GmbH", ""), ("Hauptstr. 12, 10115 Berlin", ""), ("", ""),
        ("MILCH 1,5%", "1,19 A"), ("BROT", "2,49 A"), ("KAFFEEMASCHINE", "1.004,99 B"), ("", ""),
        ("SUMME", "EUR 1.008,67"), ("Geg. Bar", "EUR 1.010,00"), ("Rückgeld", "EUR 1,33"), ("", ""),
        ("05.12.2026  18:32", "")
    ]),
    Sample(name: "receipt-restaurant-ar", isRightToLeft: true, lines: [
        ("مطعم النخلة", ""), ("فاتورة رقم ٤٥٢١", ""), ("التاريخ ٢٠٢٦/١٢/٠٣", ""), ("", ""),
        ("كشري كبير", "٤٥٫٠٠"), ("عصير", "٣٠٫٥٠"), ("", ""), ("المجموع الفرعي", "٧٥٫٥٠"),
        ("ضريبة", "١٠٫٥٧"), ("الإجمالي", "٨٦٫٠٧ ج.م"), ("", ""), ("شكرا لزيارتكم", "")
    ]),
    Sample(name: "receipt-blurry-aed", turn: -4, blur: 5, lines: [
        ("PALM GROCERY بقالة النخيل", ""), ("TAX INVOICE", ""), ("TRN 100000000000003", ""), ("", ""),
        ("Water 6x1.5L", "12.00"), ("Dates", "35.75"), ("VAT 5%", "2.39"), ("Total AED", "50.14"), ("", ""),
        ("18 Nov 2026", "")
    ]),
    Sample(name: "not-a-receipt", lines: [
        ("Happy birthday!", ""), ("", ""), ("See you on the beach,", ""), ("bring the big umbrella", "")
    ])
]

func draw(_ sample: Sample) -> CGImage? {
    let (width, row, margin) = (900.0, 58.0, 60.0)
    let height = Double(sample.lines.count) * row + 2 * margin
    guard let context = CGContext(
        data: nil, width: Int(width) + 200, height: Int(height) + 200, bitsPerComponent: 8, bytesPerRow: 0,
        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
    ) else { return nil }
    // A table under the paper.
    context.setFillColor(CGColor(red: 0.45, green: 0.36, blue: 0.29, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width + 200, height: height + 200))
    context.translateBy(x: width / 2 + 100, y: height / 2 + 100)
    context.rotate(by: sample.turn * .pi / 180)
    context.translateBy(x: -width / 2, y: -height / 2)
    context.setFillColor(CGColor(red: 0.98, green: 0.97, blue: 0.94, alpha: 1))
    context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    for (index, line) in sample.lines.enumerated() {
        let size = index == 0 ? 42.0 : 34.0
        let font = sample.isRightToLeft
            ? NSFont.systemFont(ofSize: size) : NSFont.monospacedSystemFont(ofSize: size, weight: .regular)
        let style: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: NSColor(white: 0.12, alpha: 1)]
        let y = height - margin - Double(index + 1) * row
        for (text, isAtStart) in [(line.left, true), (line.right, false)] where !text.isEmpty {
            let text = NSAttributedString(string: text, attributes: style)
            let isOnTheLeft = isAtStart != sample.isRightToLeft
            text.draw(at: NSPoint(x: isOnTheLeft ? margin : width - margin - text.size().width, y: y))
        }
    }
    guard let image = context.makeImage(), sample.blur > 0 else { return context.makeImage() }
    let source = CIImage(cgImage: image)
    let blurred = source.clampedToExtent().applyingGaussianBlur(sigma: sample.blur).cropped(to: source.extent)
    return CIContext().createCGImage(blurred, from: source.extent)
}

let folder = URL(filePath: CommandLine.arguments.dropFirst().first ?? "docs/samples")
for sample in samples {
    guard let image = draw(sample),
          let data = NSBitmapImageRep(cgImage: image)
              .representation(using: .jpeg, properties: [.compressionFactor: 0.8]) else { fatalError(sample.name) }
    try data.write(to: folder.appending(path: "\(sample.name).jpg"))
}
