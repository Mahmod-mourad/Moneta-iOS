import Core
import CoreGraphics
import Foundation
@testable import Receipts
import Testing

/// Papers on which a wrong total or currency was once called clear.
struct TotalDoubtTests {
    private func read(_ lines: String) -> ReceiptReading {
        let lines = lines.components(separatedBy: " | ")
        let height = 1 / Double(lines.count)
        let blocks = lines.enumerated().map { index, line in
            let box = CGRect(x: 0.1, y: Double(index) * height, width: 0.8, height: 0.7 * height)
            return TextBlock(text: line, box: box, confidence: 1)
        }
        let now = ReceiptFixture.date("2026-12-24") ?? .distantPast
        return ReceiptParser(calendar: ReceiptFixture.calendar).read(blocks, now: now)
    }

    /// The sign touches a currency, a colon or a bracket, and two amounts touch each other.
    @Test(arguments: [
        "Total $100.00 | Gift card $-10.00", "Summe 100,00 | Gutschein:-10,00", "Summe EUR 100,00 | Pfand EUR-5,00",
        "Total 100.00 | Loyalty (-10.00)", "الإجمالي 100.00 | خصم:-10.00", "Total 100.00 | VISA ------90.00",
        "Total 100.00 | Card 90.00/100.00", "TOTAL $45.00 | VISA $-45.00", "TOTAL $-45.00 | Amount 45.00",
        "SUMME EUR-45,00 | Betrag 45,00", "Total 100.00 | To pay 90", "Total 100.00 | Voucher -10"
    ]) func anAmountIsNotLostBecauseOfItsSign(lines: String) {
        #expect(read(lines).totals.allSatisfy { $0.certainty != .high }, "\(read(lines).totals)")
    }

    /// The amount below its word is the total itself, and not a payment that proves it.
    @Test(arguments: [
        "TOTAL | 47.75 | VAT 5% 2.39", "SUMME | 100,00 EUR | zzgl. MwSt 19% 19,00",
        "الإجمالي | ١٠٠٫٠٠ ج.م | ضريبة 14% 14.00"
    ]) func aTotalDoesNotPayItself(lines: String) {
        #expect(read(lines).totals.allSatisfy { $0.certainty != .high }, "\(read(lines).totals)")
    }

    @Test(arguments: [
        "Total 45.00 | Refund to your VISA 45.00", "REFUND ISSUED TO VISA CARD | TOTAL 45.00 | VISA 45.00",
        "RETURN | TOTAL 45.00", "CREDIT NOTE | TOTAL 45.00", "RETOURE | SUMME 45,00", "VOID | TOTAL 45.00",
        "المرتجع | الإجمالي 45.00", "إرجاع | الإجمالي 45.00", "إشعار دائن | الإجمالي 45.00",
        "الإجمالي 45.00 | المبلغ المسترد 45.00"
    ]) func aReturnIsNoClearPayment(lines: String) {
        #expect(read(lines).totals.allSatisfy { $0.certainty != .high }, "\(read(lines).totals)")
    }

    @Test(arguments: [
        "Summe 100,00 | Nettobetrag 100,00 | MwSt 19% 19,00", "Total 100.00 | Taxable amount 100.00 | VAT 14% 14.00",
        "Total 100.00 | Net 100.00 | VAT 14% 14.00", "Gesamtbetrag 100,00 | zzgl. 19% MwSt",
        "Total 100.00 | plus 12% service and 14% VAT", "Total 100.00 | VAT not included", "Total 100.00 +14%",
        "Total incl. VAT 100.00 | City tax 3.00", "الإجمالي 100.00 | غير شامل الضريبة 14%",
        "Total 100.00 | + VAT", "Total 100.00 | +14% VAT", "GESAMT | 100,00 | + 19 % MwSt", "Total 100.00 + tax",
        "الإجمالي 100.00 | + ضريبة القيمة المضافة"
    ]) func taxOnTopIsADoubt(lines: String) {
        #expect(read(lines).totals.allSatisfy { $0.certainty != .high }, "\(read(lines).totals)")
    }

    /// The word "total" stands in the line of another number.
    @Test(arguments: [
        "Top-up 50.00 | Total balance 155.00", "Amount 100.00 | Total VAT incl. 14.00", "Total 3 x $15.00",
        "Zu bezahlen 100,00 | inkl. MwSt gesamt 15,97", "Total 99.50 | To pay 100"
    ]) func anotherNumberIsNotTheTotal(lines: String) {
        #expect(read(lines).totals.allSatisfy { $0.certainty != .high }, "\(read(lines).totals)")
    }

    @Test(arguments: [
        "TOTAL | 45.00 | VISA 45.00", "TOTAL | 45.00", "TOTAL | $45.00 | VAT 5% 2.14 | VISA 45.00",
        "Total 45.00 | VISA $45.00 | No refund", "Total 45.00 | Refunds only within 14 days",
        "Summe 45,00 | Rückgabe und Erstattung nur mit Beleg innerhalb von 14 Tagen",
        "Balance due 45.00", "Total 45.00 | Total excl. VAT 42.86 | VAT 5% 2.14 | VISA 45.00",
        "Total incl. tax 45.00 | Tax 5% 2.14", "Total 45.00 | 24.12.2026 14:05 | Terminal 12-3456/7",
        "Total 45.00 | 10% off your next visit", "Summe 45,00 | Tel. +49 30 1234567 USt-IdNr. DE123456789",
        "الإجمالي 45.00 | الاستبدال والاسترجاع خلال 14 يوم", "الإجمالي 45.00 | سياسة الإرجاع والاستبدال"
    ]) func anOrdinaryPaperStaysClear(lines: String) {
        let first = read(lines).totals.first
        #expect(first?.value == 45)
        #expect(first?.certainty == .high, "\(read(lines).totals)")
    }

    /// A currency that the app does not know, or one that is only in an exchange rate.
    @Test(arguments: [
        "Total CHF 45.00 | EUR 47.10", "Total £45.00 | EUR 52.10", "Rate 1 USD = 48.50 | Total 500.00", "Total A$45.00"
    ]) func anotherCurrencyIsNotCalledClear(lines: String) {
        #expect(read(lines).currencies.allSatisfy { $0.certainty != .high }, "\(read(lines).currencies)")
    }

    @Test(arguments: ["Latte $5.00 | Total 5.00", "Total US$45.00", "TOTAL$45.00", "Total $45.00 | THANK YOU ALL"])
    func theOnlyCurrencyIsClear(lines: String) {
        #expect(read(lines).currencies.first?.value == .usd)
        #expect(read(lines).currencies.first?.certainty == .high)
    }

    /// The parser lives as long as the session, and the person may travel meanwhile.
    @Test func theCalendarFollowsThePhone() {
        #expect(Calendar.receipts.timeZone == .autoupdatingCurrent)
    }
}
