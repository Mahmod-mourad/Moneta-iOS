import Core
import DesignSystem
import UIKit

/// The export for reading: who, which accounts, and every transaction. Real text, so it can be searched and
/// read aloud.
enum ExportPDF {
    private static let body = UIFont.systemFont(ofSize: 9)
    private static let bold = UIFont.boldSystemFont(ofSize: 9)

    static func data(
        _ data: PersonalData, exportedAt: Date, locale: Locale, timeZone: TimeZone = .current
    ) -> Data {
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: text("privacy.pdf.title", locale)]
        return UIGraphicsPDFRenderer(bounds: PDFPage.size, format: format).pdfData { context in
            let page = PDFPage(context, locale: locale)
            let date = { (value: Date) in DateFormatting.string(from: value, locale: locale, timeZone: timeZone) }
            page.paragraph(text("privacy.pdf.title", locale), font: .boldSystemFont(ofSize: 20))
            page.paragraph("\(text("privacy.pdf.date", locale)): \(date(exportedAt))", font: body)
            let warnings = [data.isComplete ? nil : "privacy.pdf.incomplete", data.isStale ? "privacy.pdf.stale" : nil]
            for key in warnings.compactMap(\.self) { page.paragraph(text(key, locale), font: bold) }
            drawProfile(data.profile, page, locale)
            drawAccounts(data.accounts, page, locale)
            drawBudgets(data.budgets, page, locale)
            drawReceipts(data.receipts, page, locale, date)
            drawTransactions(data, page, locale, date)
            page.space(12)
            page.paragraph(text("privacy.pdf.rest", locale), font: body)
        }
    }

    private static func drawProfile(_ profile: PersonalData.Profile, _ page: PDFPage, _ locale: Locale) {
        let since = DateFormatting.string(from: profile.memberSince, locale: locale, timeZone: .gmt)
        heading("privacy.pdf.profile", page, locale)
        for (key, value) in [
            ("privacy.pdf.name", profile.name), ("privacy.pdf.email", profile.email), ("privacy.pdf.since", since)
        ] {
            let name = PDFPage.Cell(text: text(key, locale), from: 0, to: 0.3)
            page.row([name, .init(text: value, from: 0.3, to: 1)], font: body)
        }
    }

    private static func drawAccounts(_ accounts: [PersonalData.Account], _ page: PDFPage, _ locale: Locale) {
        heading("privacy.pdf.accounts", page, locale)
        for account in accounts {
            page.row([
                .init(text: account.name, from: 0, to: 0.7),
                .init(text: account.balance.formatted(locale: locale), from: 0.7, to: 1, isAtEnd: true)
            ], font: body)
        }
    }

    private static func drawBudgets(_ budgets: [PersonalData.Budget], _ page: PDFPage, _ locale: Locale) {
        guard !budgets.isEmpty else { return }
        heading("privacy.pdf.budgets", page, locale)
        for budget in budgets {
            page.row([
                .init(text: budget.category.title, from: 0, to: 0.7),
                .init(text: budget.limit.formatted(locale: locale), from: 0.7, to: 1, isAtEnd: true)
            ], font: body)
        }
    }

    private static func drawReceipts(
        _ receipts: [PersonalData.Receipt], _ page: PDFPage, _ locale: Locale, _ date: (Date) -> String
    ) {
        guard !receipts.isEmpty else { return }
        heading("privacy.pdf.receipts", page, locale)
        for receipt in receipts {
            page.row([
                .init(text: date(receipt.date ?? receipt.addedAt), from: 0, to: 0.3),
                .init(text: receipt.merchant, from: 0.3, to: 0.7),
                .init(text: receipt.total?.formatted(locale: locale) ?? "", from: 0.7, to: 1, isAtEnd: true)
            ], font: body)
        }
        page.paragraph(text("privacy.pdf.receipts.note", locale), font: .systemFont(ofSize: 8))
    }

    private static func drawTransactions(
        _ data: PersonalData, _ page: PDFPage, _ locale: Locale, _ date: (Date) -> String
    ) {
        heading("privacy.pdf.transactions", page, locale)
        let names = Dictionary(data.accounts.map { ($0.id, $0.name) }) { first, _ in first }
        let edges: [CGFloat] = [0, 0.16, 0.42, 0.6, 0.79, 1]
        func cells(_ texts: [String]) -> [PDFPage.Cell] {
            texts.enumerated().map { index, text in
                .init(text: text, from: edges[index], to: edges[index + 1], isAtEnd: index == texts.count - 1)
            }
        }
        let header = cells(["day", "shop", "category", "account", "amount"].map { text("privacy.pdf.\($0)", locale) })
        page.row(header, font: bold)
        for row in data.transactions {
            let account = names[row.accountID] ?? row.accountID
            let amount = row.amount.formatted(locale: locale)
            let texts = [date(row.bookedAt), row.texts.merchant, row.category.title, account, amount]
            page.row(cells(texts), font: body, header: header)
            // The person's own words are never cut, unlike a long shop name.
            let own = [row.texts.note, row.texts.tags.formatted(.list(type: .and, width: .narrow).locale(locale))]
                .filter { !$0.isEmpty }
            if !own.isEmpty { page.paragraph(own.joined(separator: " · "), font: body) }
        }
    }

    private static func heading(_ key: String, _ page: PDFPage, _ locale: Locale) {
        page.space(12)
        page.paragraph(text(key, locale), font: .boldSystemFont(ofSize: 13))
    }

    private static func text(_ key: String, _ locale: Locale) -> String { PrivacyStrings.string(key, locale: locale) }
}
