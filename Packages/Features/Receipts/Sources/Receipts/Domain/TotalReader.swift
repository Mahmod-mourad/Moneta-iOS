import Core
import Foundation

/// Finds the amount that was paid. A wrong total that is called clear is worse than none, so lines that disagree
/// lower each other.
enum TotalReader {
    private enum Kind { case due, total, other, unknown }

    /// An amount and the line it stands in.
    private struct Line {
        let kind: Kind
        /// Its place on the paper, from the top.
        let row: Int
        let amount: AmountReader.Amount
        let value: Decimal
        /// 0 to 1, for what else was found in the row.
        let share: Double
        let confidence: Double
        let box: CGRect
    }

    /// What has to be paid. It wins over a "total" before service or tax.
    private static let dueWords = [
        "grand total", "amount due", "total due", "balance due", "net total", "total net", "net payable", "to pay",
        "payable", "zu zahlen", "gesamtbetrag", "endbetrag", "endsumme", "gesamtsumme", "rechnungsbetrag", "zahlbetrag",
        "المبلغ المستحق", "المبلغ المطلوب", "المطلوب", "الإجمالي النهائي", "صافي الإجمالي"
    ]
    /// What the whole amount is called. "Net" is after a discount in some shops, and before tax in others.
    private static let totalWords = [
        "total", "amount", "summe", "gesamt", "betrag", "net",
        "المبلغ", "الإجمالي", "الاجمالي", "إجمالي", "اجمالي", "المجموع", "الصافي"
    ]
    /// Lines that also have a number and are not the total, even when they contain its word.
    private static let otherWords = [
        "subtotal", "sub total", "sub-total", "zwischensumme", "tax", "taxes", "vat", "mwst", "ust", "change",
        "tendered", "discount", "discounts", "saving", "savings", "saved", "rückgeld", "rabatt", "items", "item", "qty",
        "quantity", "pcs", "points", "punkte", "artikel", "menge", "netto", "cash", "bar", "weight",
        "kg", "gewicht", "litres", "liters", "liter", "voucher", "coupon", "gutschein", "excl", "excluding", "exkl",
        "الفرعي", "ضريبة", "الضريبة", "الباقي", "نقدا", "نقدي", "خصم", "الخصم", "المدفوع", "الكمية", "نقاط",
        "وزن", "الوزن", "كجم", "قسيمة", "غير شامل", "غير شاملة"
    ]
    /// What is taken off after a total. Then that total is not what was paid.
    private static let reductionWords = [
        "discount", "voucher", "coupon", "rabatt", "gutschein", "خصم", "الخصم", "قسيمة"
    ]
    /// With tax: then the tax in the line does not make it another amount.
    private static let withWords = ["incl", "including", "inkl", "inklusive", "شامل", "شاملة", "شاملا"]
    private static let withoutWords = ["excl", "excluding", "exkl", "غير شامل", "غير شاملة"]
    /// "Bar Italia" is a shop. "Bar 10,00" is cash.
    private static let shopWords = ["bar", "cash", "item", "items", "net", "points"]

    /// Not a name of a shop.
    static func isAboutAmounts(_ text: String) -> Bool {
        text.has((dueWords + totalWords + otherWords).filter { !shopWords.contains($0) })
    }

    static func totals(_ rows: [ReceiptRow]) -> [Candidate<Decimal>] {
        let lines = rows.indices.flatMap { lines(at: $0, in: rows) }
        let ranked = lines.filter { $0.kind == .due || $0.kind == .total }
        // "Total 5" next to "Total 120.00" counts things.
        let hasCents = ranked.contains { $0.amount.hasDecimals }
        let totals = ranked.filter { $0.amount.hasDecimals || !hasCents }
        // Without its word, the total is most often the largest amount.
        let largest = lines.filter { $0.kind == .unknown }.map(\.value).max()
        let highest = totals.map(\.value).max()
        let due = totals.filter { $0.kind == .due }
        let first = (due.isEmpty ? totals : due).map(\.value)
        // The lines name different amounts, or something was taken off after the total.
        let isInDoubt = Set(first).count > 1 || (first.max() ?? 0) < (highest ?? 0)
            || isFollowedByAnother(due.isEmpty ? totals : due, isDue: !due.isEmpty, lines, rows)
        return Candidate.best(lines.map { line in
            let isTotal = line.kind == .due || line.kind == .total
            let isCount = isTotal && hasCents && !line.amount.hasDecimals
            let isHighest = line.value == (isTotal ? highest : largest)
            let points: Double = switch line.kind {
            case _ where isCount: 0.2
            case .due where isInDoubt: isHighest ? 0.73 : 0.71
            case .due: 0.95
            case .total where isInDoubt: isHighest ? 0.7 : 0.66
            case .total: 0.9
            case .other: 0.1
            case .unknown: isHighest ? 0.48 : 0.3
            }
            return Candidate(value: line.value, score: points * line.share * line.confidence, box: line.box)
        })
    }

    /// Something after the last total can still change it: a voucher, or an amount under a word that is not known here.
    private static func isFollowedByAnother(
        _ totals: [Line], isDue: Bool, _ lines: [Line], _ rows: [ReceiptRow]
    ) -> Bool {
        guard let last = totals.map(\.row).max() else { return false }
        let values = totals.map(\.value)
        let isReduced = rows[(last + 1)...].contains {
            $0.text.has(reductionWords) && $0.text.contains(where: \.isNumber)
        }
        return isReduced || (!isDue && lines.contains {
            $0.kind == .unknown && $0.row > last && !values.contains($0.value)
        })
    }

    private static func kind(_ text: String) -> Kind {
        let isTotal = text.has(dueWords + totalWords)
        if isTotal, text.has(withWords), !text.has(withoutWords) { return .due }
        if text.has(otherWords) { return .other }
        return text.has(dueWords) ? .due : isTotal ? .total : .unknown
    }

    private static func lines(at index: Int, in rows: [ReceiptRow]) -> [Line] {
        let kind = kind(rows[index].text)
        let isTotal = kind == .due || kind == .total
        var source = rows[index]
        // The word stands over its amount.
        if isTotal, !source.text.contains(where: \.isNumber), index + 1 < rows.count,
           isOnlyAmount(rows[index + 1].text) { source = rows[index + 1] }
        // Money back is no payment, and is left out.
        guard !isTotal || !DigitText.isNegative(source.text) else { return [] }
        let found = AmountReader.amounts(in: source.text).filter { $0.value > 0 }
        let withCents = found.filter(\.hasDecimals)
        // The last one: before it there may be a count of things. In Arabic the count is behind it, without cents.
        guard let last = withCents.last ?? found.last, isTotal || last.hasDecimals else { return [] }
        // "Total - 5.00" can be a dash or a minus.
        let isDoubtful = !last.isCertain || (isTotal && source.text.contains(/-\s+\P{L}{0,2}\d/))
        let confidence = min(rows[index].confidence, source.confidence)
        func line(_ value: Decimal, _ share: Double) -> Line {
            Line(
                kind: kind, row: index, amount: last, value: value, share: isDoubtful ? share * 0.6 : share,
                confidence: confidence, box: source.box
            )
        }
        guard isTotal else { return [line(last.value, 1)] }
        if let joined = last.joined { return [line(joined, 1), line(last.value, 0.95)] }
        let others = Set(withCents.map(\.value)).subtracting([last.value])
        return [line(last.value, others.isEmpty ? 1 : 0.8)] + others.map { line($0, 0.75) }
    }

    /// One amount with cents and at most its currency.
    private static func isOnlyAmount(_ text: String) -> Bool {
        let amounts = AmountReader.amounts(in: text)
        guard amounts.count == 1, amounts[0].hasDecimals, DigitText.tokens(in: text).count == 1 else { return false }
        let letters = text.count(where: \.isLetter)
        return letters == 0 || (letters <= 4 && !CurrencyReader.currencies(in: text).isEmpty)
    }
}
