import Core
import Foundation

/// Finds the total, the currency, the date and the shop in the text of a receipt.
///
/// Rules and no model: they can be tested, they run without a network, and each guess says how it was found.
struct ReceiptParser: Sendable {
    let calendar: Calendar

    static let most = 3
    /// A photo of a book page or worse must not keep the phone busy. No receipt has this many pieces of text.
    private static let mostBlocks = 600

    /// What stands at the top and is not the name.
    private static let headings = [
        "receipt", "invoice", "rechnung", "quittung", "beleg", "فاتورة", "إيصال", "tel", "www"
    ]

    func read(_ blocks: [TextBlock], now: Date) -> ReceiptReading {
        let rows = ReceiptRow.rows(from: Array(blocks.prefix(Self.mostBlocks)))
        let totals = TotalReader.totals(rows)
        return ReceiptReading(
            totals: totals, currencies: currencies(rows, total: totals.first), dates: dates(rows, now),
            merchants: merchants(rows, now)
        )
    }

    private func currencies(_ rows: [ReceiptRow], total: Candidate<Decimal>?) -> [Candidate<Currency>] {
        let named = rows.map { (row: $0, currencies: CurrencyReader.currencies(in: $0.text)) }
        let sure = total?.certainty == .high ? total : nil
        let own = named.first { $0.row.box == sure?.box }?.currencies ?? []
        let isMixed = Set(named.flatMap(\.currencies)).count > 1
            || rows.contains { CurrencyReader.namesAnother(in: $0.text) }
        return Candidate.best(named.flatMap { row, currencies in
            currencies.map { currency in
                // Next to an amount it is about money. In an address or an advert it may not be.
                var points = AmountReader.amounts(in: row.text).isEmpty || isRate(row.text) ? 0.5 : 0.9
                // Another currency may be an exchange rate. Only the one of the total is sure then.
                if isMixed { points = own == [currency] ? 0.9 : min(points, 0.6) }
                return Candidate(value: currency, score: points * row.confidence, box: row.box)
            }
        })
    }

    /// "1 USD = 48.50" is about two currencies, and need not name the other one.
    private func isRate(_ text: String) -> Bool { text.contains("=") || text.has(["rate", "kurs", "سعر الصرف"]) }

    private func dates(_ rows: [ReceiptRow], _ now: Date) -> [Candidate<Date>] {
        Candidate.best(rows.flatMap { row in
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
            return letters >= 3 && letters > digits * 2 && !TotalReader.isAboutAmounts(row.text)
                && !row.text.has(Self.headings)
                // A thing that was bought.
                && !AmountReader.amounts(in: row.text).contains(where: \.hasDecimals)
        }
        let tallest = names.map(\.box.height).max() ?? 0
        return Candidate.best(names.enumerated().map { index, row in
            // The name is at the top and is often the largest text.
            let points = [0.7, 0.5, 0.35][min(index, 2)] + (row.box.height == tallest ? 0.15 : 0)
            return Candidate(value: String(row.text.prefix(60)), score: points * row.confidence, box: row.box)
        })
    }
}

extension Candidate {
    /// Each value once, with its highest score.
    static func best(_ found: [Candidate]) -> [Candidate] {
        var kept: [Candidate] = []
        // `sorted` does not keep the order of equals, so the place on the paper decides.
        for next in found.sorted(by: { ($0.score, $1.box.minY) > ($1.score, $0.box.minY) })
        where !kept.contains(where: { $0.value == next.value }) {
            kept.append(next)
        }
        return Array(kept.prefix(ReceiptParser.most))
    }
}

extension String {
    /// Whole words only: "bar" is not in "Barcelona".
    func has(_ words: [String]) -> Bool {
        let padded = " " + lowercased().map { $0.isLetter || $0 == "-" ? $0 : " " }.reduce(into: "") {
            if !($0.last == " " && $1 == " ") { $0.append($1) }
        } + " "
        return words.contains { padded.contains(" \($0) ") }
    }
}
