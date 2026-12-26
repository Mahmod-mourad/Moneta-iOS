import CoreGraphics
import Foundation
@testable import Receipts
import Testing

/// Lines around the total. The rule: when a line after it could change it, it is not called clear.
struct TotalLinesTests {
    private func totals(_ lines: String) -> [Candidate<Decimal>] {
        let lines = lines.components(separatedBy: " / ")
        let height = 1 / Double(lines.count)
        let blocks = lines.enumerated().map { index, line in
            let box = CGRect(x: 0.1, y: Double(index) * height, width: 0.8, height: 0.7 * height)
            return TextBlock(text: line, box: box, confidence: 1)
        }
        let now = ReceiptFixture.date("2026-12-24") ?? .distantPast
        return ReceiptParser(calendar: ReceiptFixture.calendar).read(blocks, now: now).totals
    }

    @Test(arguments: [
        "Grand total 100.00 / Loyalty -10.00 / Remaining 90.00",
        "Grand total 100.00 / Loyalty -10.00",
        "Gesamtbetrag 100,00 / Pfand -5,00 / Restbetrag 95,00",
        "Total incl. VAT 100.00 / Gift card 10.00 / Charged 90.00",
        "Total due 100.00 / Deposit paid 10.00 / Balance 90.00",
        "Amount due 20.00 / Tip 4.00 / Charged 24.00",
        "Grand total 100.00 / Vouchers -10.00 / VISA 90.00",
        "Grand total 100.00 / Vouchers \u{2013}10.00",
        "Gesamtsumme 100,00 / Anzahlung -50,00 / Rest 50,00",
        "Gesamt inkl. MwSt 100,00 / Geschenkkarte 10,00 / EC-Karte 90,00",
        "Total 100.00 / Discount 10.00 / Amount 90.00",
        "الإجمالي شامل الضريبة 100.00 / بطاقة هدية 10.00 / المتبقي 90.00",
        "المبلغ المستحق ١٠٠٫٠٠ / عربون ١٠٫٠٠ / المتبقي ٩٠٫٠٠",
        // Known words, but the amounts do not fit the total.
        "Total 100.00 / Points -10.00 / Cash 90.00",
        "Total 100.00 / Discounts -10.00 / Cash 90.00",
        "Total 100.00 / Saved 10.00 / Cash 90.00",
        "Total 100.00 / Cash 90.00",
        "Total 47.75 / VAT 5% 2.39 / Cash 50.14",
        "Total 47.75 / VAT 5% 2.39",
        "Summe 47,75 / MwSt 5% 2,39 / Bar 50,14",
        "Summe 100,00 / Punkte -10,00 / Bar 90,00",
        "الإجمالي 100.00 / نقاط 10.00 / نقدا 90.00",
        // Tax on top, also of a "grand total".
        "Gesamtbetrag 47,75 / zzgl. MwSt 5% 2,39 / mit MwSt 50,14",
        "Net total 47.75 / VAT 5% 2.39",
        "Grand total 47.75 / VAT 5% 2.39 / Including VAT 50.14",
        "Amount due 47.75 / Tax 5% 2.39 / With tax 50.14",
        "Gesamtsumme 100,00 / zzgl. 19% MwSt 19,00",
        "المبلغ المستحق 100.00 / ضريبة 14% 14.00 / شامل الضريبة 114.00",
        "Total 100.00 / VAT 14% on 100.00 14.00",
        "Summe 100,00 / Netto 100,00 / MwSt 19% 19,00",
        // A percentage is not always tax.
        "Total incl. VAT 100.00 / Service 12% 12.00",
        "Total incl. VAT 100.00 / Discount 10% 10.00",
        "Summe inkl. MwSt 100,00 / 10% Rabatt 10,00",
        "Total incl. tax 45.00 / Tip 15% 6.75",
        // The total and another amount in one line, and money back below it.
        "Total 100.00 / Card 90.00 of 100.00",
        "Total 100.00 / Now only 90.00 instead of 100.00",
        "Total 100.00 / Cash 100.00 / Change 10.00",
        "Total 100.00 / Change 10.00",
        "REFUND / TOTAL 45.00 / VISA -45.00",
        "TOTAL 45.00 / VISA -45.00",
        "GUTSCHRIFT / SUMME 45,00",
        "Summe 100,00 / Rest 90,-",
        "Total 100.00 / Paid by app $90",
        // Without cents.
        "Total 100.00 / Service charge 20 / Cash 120",
        "Total 100 / Credit 10 / Remaining 90",
        "Grand total 100.00 / Paid 50 / Rest 50",
        "Summe 100 EUR / Guthaben 10 / Offen 90 EUR",
        "الإجمالي ١٠٠ جنيه / رصيد ١٠ / المتبقي ٩٠ جنيه",
        // The line itself says something else.
        "Fare 45.00 / Total km 12.50",
        "Total kWh 30.50 / Paid 45.00",
        "Gesamt km 312,50 / Miete 45,00",
        "إجمالي الساعات 3.50 / 45.00",
        "Total 100.00 (you pay 90.00)",
        "You pay 90.00 / Total 100.00"
    ]) func aLineAfterTheTotalPutsItInDoubt(lines: String) {
        let totals = totals(lines)
        #expect(!totals.isEmpty)
        #expect(totals.allSatisfy { $0.certainty != .high }, "\(totals)")
    }

    @Test(arguments: [
        "Total 45.00 / Cash 50.00 / Change 5.00",
        "Grand total 45.00 / VISA 45.00 / Change 0.00",
        "Summe 45,00 / Steuer Netto Brutto / A 7% 2,94 45,00 42,06",
        "Amount 100.00 / Discount 55.00 / Total 45.00",
        "Betrag 100,00 / Rabatt 55,00 / Summe 45,00",
        "المبلغ 100.00 / خصم 55.00 / الإجمالي 45.00",
        "Minimum to pay 10.00 / Total 45.00",
        "TOTAL EUR 45.00 ($48.90)",
        "Total AED 45.00 (USD 12.25)",
        "Amount 45.00",
        "Total 45.00 / VAT 5% 2.14 / VISA 45.00",
        "Total 45.00 / VAT 5% 2.14 / Cash 50.00 / Change 5.00",
        "Total incl. VAT 45.00 / VAT 5% 2.14",
        "Total 45 / VISA 45",
        "Total 45 / Cash 50 / Change 5",
        "Summe 45,- / EC-Karte 45,-",
        "Total 45.00 / Tendered 50.00 / Change 5.00",
        "Summe 45,00 / MwSt 19% 7,18 / Netto 37,82 / Kartenzahlung 45,00",
        "Summe 45,00 / 7% MwSt 2,94 Netto 42,06 Brutto 45,00",
        "Total 45.00 / Tel 0223456789 / Order 1234",
        "Total 45.00 / Card 45.00 / No refund without receipt",
        "Total 45.00 / Items can be returned within 14 days",
        "الإجمالي 45.00 / لا يوجد استرداد بدون إيصال",
        "Total 45 EUR",
        "TOTAL ------45.00",
        "الإجمالي شامل ضريبة القيمة المضافة 45.00 ج.م"
    ]) func anOrdinaryTotalStaysClear(lines: String) {
        let first = totals(lines).first
        #expect(first?.value == 45)
        #expect(first?.certainty == .high)
    }

    @Test(arguments: [
        "Total 45.00 / Amount paid 50.00 / Change 5.00",
        "Total 45.00 / Amount received 50.00 / Change 5.00",
        "Summe 45,00 / Gegebener Betrag 50,00 / Rückgeld 5,00",
        "الإجمالي 45.00 / المبلغ المستلم 50.00 / الباقي 5.00",
        "Total 45.00 / Total paid 50.00 / Change 5.00",
        "Summe 45,00 / Summe gegeben 50,00 / Rückgeld 5,00",
        "Net 40.00 / VAT 5.00 / Gross 45.00",
        "TOTAL 45.00 - VISA",
        "TOTAL 45.00 - THANK YOU"
    ]) func whatWasHandedOverIsNotTheTotal(lines: String) {
        #expect(totals(lines).first?.value == 45)
    }

    @Test(arguments: [
        "TOTAL -€ 10.66", "TOTAL -$ 10.66", "TOTAL:-$10.66", "SUMME -EUR 10,66", "SUMME 10,66 €-", "SUMME 10,66 EUR -",
        "TOTAL \u{2013}$10.66", "TOTAL \u{2013}10.66", "الإجمالي -ج.م 10.66", "الإجمالي ١٠٫٦٦- ج.م",
        "Total (USD 10.66)", "TOTAL / -$10.66", "TOTAL / -€ 10.66",
        "TOTAL -$45", "TOTAL -45", "TOTAL 45-", "TOTAL (45)", "الإجمالي -ج.م ٤٥",
        "TOTAL -€10.66 (-$12.00)", "TOTAL \u{2011}10.66"
    ]) func moneyBackIsNoTotal(lines: String) {
        #expect(totals(lines).isEmpty, "\(totals(lines))")
    }

    /// The mark can be a dash or a minus, or another line repeats the amount without it.
    @Test(arguments: [
        "SUMME - EUR 10,66", "TOTAL \u{2013} 10.66", "TOTAL -10.66 / Amount 10.66", "TOTAL -10.66 / VISA 10.66",
        "TOTAL $10.66- REFUND", "TOTAL 10.66 CR"
    ]) func whatMayBeMoneyBackIsNotClear(lines: String) {
        #expect(totals(lines).allSatisfy { $0.certainty != .high }, "\(totals(lines))")
    }

    @Test func aTimeIsNoYear() {
        let now = ReceiptFixture.date("2026-12-24") ?? .distantPast
        #expect(DateReader.dates(in: "21 Dec 19h40", now: now, calendar: ReceiptFixture.calendar).isEmpty)
    }
}
