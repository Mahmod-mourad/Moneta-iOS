import Foundation
import PDFKit
import Testing
import UIKit
@testable import DesignSystem

/// What someone can search for and copy from a document, not only what it looks like.
@MainActor
struct PDFPageTests {
    private static let texts = [
        "المصروفات", "المجاميع", "الإيجار", "مطعم النيل", "7 Eleven", "€1,307.65", "Müller Straße", "إجمالي الشهر"
    ]

    private func document(_ language: String, bold: Bool) throws -> PDFDocument {
        let data = UIGraphicsPDFRenderer(bounds: PDFPage.size).pdfData { context in
            let page = PDFPage(context, locale: Locale(identifier: language))
            let font = bold ? UIFont.boldSystemFont(ofSize: 12) : .systemFont(ofSize: 12)
            for text in Self.texts {
                let cells = [
                    PDFPage.Cell(text: text, from: 0, to: 0.5),
                    PDFPage.Cell(text: text, from: 0.5, to: 1, isAtEnd: true)
                ]
                page.row(cells, font: font)
                page.paragraph(text, font: font)
            }
        }
        if let folder = ProcessInfo.processInfo.environment["PDF_FOLDER"] {
            try data.write(to: URL(filePath: folder).appending(path: "\(language)-\(bold).pdf"))
        }
        return try #require(PDFDocument(data: data))
    }

    @Test(arguments: ["en", "ar"], [false, true]) func everyTextCanBeFound(language: String, bold: Bool) throws {
        let document = try document(language, bold: bold)
        for text in Self.texts {
            #expect(document.findString(text, withOptions: []).count >= 2, "\(text) in \(document.string ?? "")")
        }
    }
}
