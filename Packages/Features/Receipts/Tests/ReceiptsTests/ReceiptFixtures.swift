import Core
import CoreGraphics
import Foundation
@testable import Receipts

/// Receipts as text. A tab puts the rest of the line in a block of its own, as the recognizer does with columns.
///
/// I wrote these from what receipts look like. They are not scans of real ones.
struct ReceiptFixture: Sendable, CustomStringConvertible {
    let name: String
    let text: String
    /// Nil when there is no total to find.
    let total: String?
    let currency: Currency?
    let date: String?
    let merchant: String?
    var description: String { name }

    var blocks: [TextBlock] {
        let lines = text.split(separator: "\n")
        return lines.enumerated().flatMap { index, line in
            line.split(separator: "\t").enumerated().map { column, part in
                TextBlock(
                    text: String(part),
                    box: CGRect(
                        x: 0.1 + Double(column) * 0.5, y: Double(index) / Double(lines.count),
                        width: 0.35, height: 0.7 / Double(lines.count)
                    ),
                    confidence: 1
                )
            }
        }
    }

    static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Africa/Cairo") ?? .gmt
        return calendar
    }()

    static func date(_ text: String) -> Date? {
        let parts = text.split(separator: "-").compactMap { Int($0) }
        return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
    }

    static let all: [ReceiptFixture] = [
        .init(name: "Cafe, dollars", text: """
        BLUE BOTTLE COFFEE
        300 Webster St, Oakland
        12/21/2026  09:14
        Latte\t5.50
        Croissant\t4.25
        Subtotal\t9.75
        Tax\t0.91
        TOTAL\t$10.66
        VISA ****1234
        """, total: "10.66", currency: .usd, date: "2026-12-21", merchant: "BLUE BOTTLE COFFEE"),
        .init(name: "Supermarket, German", text: """
        REWE Markt GmbH
        Hauptstr. 12, 10115 Berlin
        MILCH 1,5%\t1,19 A
        BROT\t2,49 A
        KÄSE\t1.004,99 B
        SUMME\tEUR 1.008,67
        Geg. Bar\tEUR 1.010,00
        Rückgeld\tEUR 1,33
        05.12.2026  18:32
        """, total: "1008.67", currency: .eur, date: "2026-12-05", merchant: "REWE Markt GmbH"),
        .init(name: "Arabic with Arabic digits", text: """
        مطعم النيل
        فاتورة رقم ٤٥٢١
        التاريخ ٢٠٢٦/١٢/٠٣
        كشري كبير\t٤٥٫٠٠
        عصير\t٣٠٫٥٠
        المجموع الفرعي\t٧٥٫٥٠
        ضريبة\t١٠٫٥٧
        الإجمالي\t٨٦٫٠٧ ج.م
        """, total: "86.07", currency: .egp, date: "2026-12-03", merchant: "مطعم النيل"),
        .init(name: "Emirates, both languages", text: """
        CARREFOUR كارفور
        TAX INVOICE
        TRN 100012345600003
        Water 6x1.5L\t12.00
        Dates\t35.75
        VAT 5%\t2.39
        Total AED\t50.14
        18 Nov 2026
        """, total: "50.14", currency: .aed, date: "2026-11-18", merchant: "CARREFOUR كارفور"),
        .init(name: "Saudi pharmacy", text: """
        صيدلية الدواء
        الرياض
        بنادول\t14.50 ر.س
        المبلغ المستحق\t14.50 ر.س
        نقدا\t20.00
        الباقي\t5.50
        14-12-2026
        """, total: "14.50", currency: .sar, date: "2026-12-14", merchant: "صيدلية الدواء"),
        .init(name: "Total over its amount", text: """
        Koshary Abou Tarek
        2026-12-10
        AMOUNT DUE
        EGP 1,234.50
        Thank you
        """, total: "1234.50", currency: .egp, date: "2026-12-10", merchant: "Koshary Abou Tarek"),
        .init(name: "No word for the total", text: """
        City Parking
        Entry 08:10  Exit 11:45
        20/12/2026
        €7.50
        """, total: "7.50", currency: .eur, date: "2026-12-20", merchant: "City Parking"),
        .init(name: "Grand total after service", text: """
        The Harbour Grill
        Table 4  Guests 2
        Fish\t24.00
        Steak\t38.00
        Total\t62.00
        Service 12%\t7.44
        Grand Total\t69.44
        Cash\t100.00
        Change\t30.56
        Dec 19, 2026
        """, total: "69.44", currency: nil, date: "2026-12-19", merchant: "The Harbour Grill"),
        .init(name: "Heading before the name", text: """
        RECEIPT
        Tel 02 2735 1234
        Diwan Bookstore
        Novel\t250.00
        Total: 250.00 LE
        1/12/2026
        """, total: "250.00", currency: .egp, date: "2026-12-01", merchant: "Diwan Bookstore"),
        .init(name: "Whole amounts", text: """
        Taxi Cairo
        ٢٤/١٢/٢٠٢٦
        المجموع ٨٥ جنيه
        """, total: "85", currency: .egp, date: "2026-12-24", merchant: "Taxi Cairo"),
        .init(name: "Not a receipt", text: """
        Happy birthday
        See you on the beach
        """, total: nil, currency: nil, date: nil, merchant: "Happy birthday"),
        .init(name: "Only a date", text: """
        Meeting notes
        3 December 2026
        """, total: nil, currency: nil, date: "2026-12-03", merchant: "Meeting notes")
    ]
}
