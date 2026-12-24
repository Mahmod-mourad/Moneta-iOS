import Core
import DesignSystem
import SwiftUI
import UIKit

/// The report on paper. The words are real text, which can be searched, copied and read aloud. Only the chart is a drawing
/// of the view from the screen, and its numbers are in the table under it (ADR 029).
@MainActor
enum ReportPDF {
    private static let body = UIFont.systemFont(ofSize: 10)
    private static let bold = UIFont.boldSystemFont(ofSize: 10)

    static func data(_ set: ReportSet, _ report: Report, text: ReportText) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        let title = "\(text("reports.pdf.title")) – \(text.title(of: set.period))"
        format.documentInfo = [kCGPDFContextTitle as String: title]
        return UIGraphicsPDFRenderer(bounds: PDFPage.size, format: format).pdfData { context in
            let page = PDFPage(context, locale: text.locale)
            page.paragraph("Moneta", font: bold)
            page.paragraph(title, font: .boldSystemFont(ofSize: 20))
            let last = report.days.last?.day ?? set.period.start
            page.paragraph(text("reports.pdf.range", text.day(set.period.start), text.day(last)), font: body)
            page.paragraph(text("reports.pdf.currency", report.currency.rawValue), font: body)
            if set.isStale { page.paragraph(text("reports.stale"), font: bold) }
            totals(report, page, text)
            categories(report, page, text)
            payments(report, page, text)
            if set.period.length == .month { budgets(set.budgets, page, text) }
            page.space(12)
            page.paragraph(text("reports.pdf.footer"), font: .systemFont(ofSize: 8))
        }
    }

    private static func totals(_ report: Report, _ page: PDFPage, _ text: ReportText) {
        heading("reports.pdf.totals", page, text)
        row(text("reports.income"), report.income, page, text)
        row(text("reports.spending"), report.spending, page, text)
        if !report.refunds.isZero { row(text("reports.refunds"), report.refunds, page, text) }
        row(text("reports.net"), report.net, page, text, font: bold)
    }

    private static func categories(_ report: Report, _ page: PDFPage, _ text: ReportText) {
        heading("reports.categories", page, text)
        guard !report.categories.isEmpty else {
            return page.paragraph(text("reports.categories.empty"), font: body)
        }
        chart(report, page, text)
        for slice in report.categories {
            page.row([
                .init(text: text.category(slice.name), from: 0, to: 0.5),
                .init(text: text.percent(slice.share), from: 0.5, to: 0.7, isAtEnd: true),
                .init(text: slice.amount.formatted(locale: text.locale), from: 0.7, to: 1, isAtEnd: true)
            ], font: body)
        }
    }

    private static func payments(_ report: Report, _ page: PDFPage, _ text: ReportText) {
        guard !report.largest.isEmpty else { return }
        heading("reports.pdf.largest", page, text)
        for payment in report.largest {
            page.row([
                .init(text: text.shortDay(payment.bookedAt), from: 0, to: 0.15),
                .init(text: payment.merchant, from: 0.15, to: 0.5),
                .init(text: text.category(payment.category), from: 0.5, to: 0.7),
                // Without a minus, as all other spending here.
                .init(text: payment.amount.negated.formatted(locale: text.locale), from: 0.7, to: 1, isAtEnd: true)
            ], font: body)
        }
    }

    private static func budgets(_ budgets: [ReportBudget]?, _ page: PDFPage, _ text: ReportText) {
        heading("reports.budgets", page, text)
        guard let budgets, !budgets.isEmpty else {
            let key = budgets == nil ? "reports.budgets.unknown" : "reports.budgets.empty"
            return page.paragraph(text(key), font: body)
        }
        for budget in budgets {
            page.row([
                .init(text: text.category(budget.category), from: 0, to: 0.3),
                .init(text: text.used(budget), from: 0.3, to: 0.85),
                .init(text: text.percent(Decimal(budget.percent) / 100), from: 0.85, to: 1, isAtEnd: true)
            ], font: body)
        }
        page.paragraph(text("reports.budgets.footer"), font: .systemFont(ofSize: 8))
    }

    /// Drawn as shapes, not as a picture, so it stays sharp when it is printed.
    private static func chart(_ report: Report, _ page: PDFPage, _ text: ReportText) {
        let isRightToLeft = text.locale.language.characterDirection == .rightToLeft
        // More would not fit on a page. The table has them all.
        let view = CategoryChart(slices: Array(report.categories.prefix(15)), text: text, isPrinted: true)
            .frame(width: PDFPage.width)
            .environment(\.colorScheme, .light)
            .environment(\.locale, text.locale)
            .environment(\.layoutDirection, isRightToLeft ? .rightToLeft : .leftToRight)
            .dynamicTypeSize(.medium)
        ImageRenderer(content: view).render { size, draw in
            page.picture(height: size.height) { context in
                // SwiftUI draws with the origin at the bottom, as PDF does. UIKit has turned it over.
                context.translateBy(x: 0, y: size.height)
                context.scaleBy(x: 1, y: -1)
                draw(context)
            }
        }
        page.space(6)
    }

    private static func heading(_ key: String, _ page: PDFPage, _ text: ReportText) {
        page.space(12)
        // Not alone at the end of a page.
        page.keepTogether(60)
        page.paragraph(text(key), font: .boldSystemFont(ofSize: 13))
    }

    private static func row(
        _ name: String, _ amount: Money, _ page: PDFPage, _ text: ReportText, font: UIFont = body
    ) {
        page.row([
            .init(text: name, from: 0, to: 0.6),
            .init(text: amount.formatted(locale: text.locale), from: 0.6, to: 1, isAtEnd: true)
        ], font: font)
    }
}
