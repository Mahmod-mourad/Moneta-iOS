import Core
import Foundation

/// Finds the total, the currency, the date and the shop in the text of a receipt.
///
/// Rules and no model: they can be tested, they run without a network, and each guess says how it was found.
struct ReceiptParser: Sendable {
    let calendar: Calendar

    private static let most = 3
    /// A photo of a book page or worse must not keep the phone busy. No receipt has this many pieces of text.
    private static let mostBlocks = 600
    /// What has to be paid. It wins over a "total" before service or tax.
    private static let dueWords = [
        "grand total", "amount due", "total due", "zu zahlen", "gesamtbetrag", "المبلغ المستحق", "الإجمالي النهائي"
    ]
    /// What the whole amount is called.
    private static let totalWords = dueWords + [
        "total", "summe", "gesamt", "الإجمالي", "الاجمالي", "إجمالي", "اجمالي", "المجموع"
    ]
    /// Lines that also have an amount and are not the total, even when they contain its word.
    private static let otherWords = [
        "subtotal", "sub total", "sub-total", "zwischensumme", "tax", "vat", "mwst", "ust", "change", "cash",
        "tendered",
        "discount", "saving", "rückgeld", "bar", "rabatt", "items", "netto", "الفرعي", "ضريبة", "الضريبة", "الباقي",
        "نقدا", "نقدي", "خصم", "المدفوع"
    ]

    /// What stands at the top and is not the name.
    private static let headings = [
        "receipt", "invoice", "rechnung", "quittung", "beleg", "فاتورة", "إيصال", "tel", "www"
    ]

    func read(_ blocks: [TextBlock], now: Date) -> ReceiptReading {
        let rows = ReceiptRow.rows(from: Array(blocks.prefix(Self.mostBlocks)))
        return ReceiptReading(
            totals: totals(rows), currencies: currencies(rows), dates: dates(rows, now), merchants: merchants(rows, now)
        )
    }

    private func totals(_ rows: [ReceiptRow]) -> [Candidate<Decimal>] {
        var found: [Candidate<Decimal>] = []
        var withoutWord: [Int] = []
        for (index, row) in rows.enumerated() {
            let isOther = Self.has(Self.otherWords, row.text)
            let isTotal = !isOther && Self.has(Self.totalWords, row.text)
            var source = row
            var amounts = AmountReader.amounts(in: row.text)
            if isTotal, amounts.isEmpty, index + 1 < rows.count, !Self.has(Self.otherWords, rows[index + 1].text) {
                // The word stands over its amount.
                source = rows[index + 1]
                amounts = AmountReader.amounts(in: source.text)
            }
            // The last number: before it there may be a count of things.
            guard let amount = amounts.last, amount.value > 0, isTotal || amount.hasDecimals else { continue }
            let points = isTotal ? (Self.has(Self.dueWords, row.text) ? 0.95 : 0.9) : isOther ? 0.1 : 0.3
            if !isTotal, !isOther { withoutWord.append(found.count) }
            let score = points * (amount.isCertain ? 1 : 0.6) * min(row.confidence, source.confidence)
            found.append(Candidate(value: amount.value, score: score, box: source.box))
        }
        // Without its word, the total is most often the largest amount.
        if let index = withoutWord.max(by: { found[$0].value < found[$1].value }) {
            let largest = found[index]
            found[index] = Candidate(value: largest.value, score: largest.score * 1.6, box: largest.box)
        }
        return best(found)
    }

    private func currencies(_ rows: [ReceiptRow]) -> [Candidate<Currency>] {
        best(rows.flatMap { row in
            CurrencyReader.currencies(in: row.text).map { currency in
                // Next to an amount it is about money. In an address or an advert it may not be.
                let points = AmountReader.amounts(in: row.text).isEmpty ? 0.5 : 0.9
                return Candidate(value: currency, score: points * row.confidence, box: row.box)
            }
        })
    }

    private func dates(_ rows: [ReceiptRow], _ now: Date) -> [Candidate<Date>] {
        best(rows.flatMap { row in
            DateReader.dates(in: row.text, now: now, calendar: calendar).map {
                Candidate(value: $0.date, score: $0.score * row.confidence, box: row.box)
            }
        })
    }

    /// One of the first lines, as long as it reads like a name.
    private func merchants(_ rows: [ReceiptRow], _ now: Date) -> [Candidate<String>] {
        let names = rows.prefix(6).filter { row in
            let letters = row.text.filter(\.isLetter).count
            let digits = row.text.filter(\.isNumber).count
            return letters >= 3 && letters > digits * 2 && !Self.has(Self.totalWords + Self.otherWords, row.text)
                && !Self.has(Self.headings, row.text)
                // A thing that was bought.
                && !AmountReader.amounts(in: row.text).contains(where: \.hasDecimals)
        }
        let tallest = names.map(\.box.height).max() ?? 0
        return best(names.enumerated().map { index, row in
            // The name is at the top and is often the largest text.
            let points = [0.7, 0.5, 0.35][min(index, 2)] + (row.box.height == tallest ? 0.15 : 0)
            return Candidate(value: String(row.text.prefix(60)), score: points * row.confidence, box: row.box)
        })
    }

    /// Each value once, with its highest score.
    private func best<Value>(_ found: [Candidate<Value>]) -> [Candidate<Value>] {
        var kept: [Candidate<Value>] = []
        // `sorted` does not keep the order of equals, so the place on the paper decides.
        for next in found.sorted(by: { ($0.score, $1.box.minY) > ($1.score, $0.box.minY) })
        where !kept.contains(where: { $0.value == next.value }) {
            kept.append(next)
        }
        return Array(kept.prefix(Self.most))
    }

    /// Whole words only: "bar" is not in "Barcelona".
    private static func has(_ words: [String], _ text: String) -> Bool {
        let padded = " " + text.lowercased().map { $0.isLetter || $0 == "-" ? $0 : " " }.reduce(into: "") {
            if !($0.last == " " && $1 == " ") { $0.append($1) }
        } + " "
        return words.contains { padded.contains(" \($0) ") }
    }
}
