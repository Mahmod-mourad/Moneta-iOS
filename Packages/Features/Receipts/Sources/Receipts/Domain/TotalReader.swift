import Core
import Foundation

/// Finds the amount that was paid. A wrong total that is called clear is worse than none, so lines that disagree
/// lower each other.
enum TotalReader {
    private enum Kind { case due, total, weak, other, unknown }

    /// An amount and the line it stands in.
    private struct Line {
        var kind: Kind
        /// Its place on the paper, from the top.
        let row: Int
        /// The row of the amount, which can be the one below.
        let amountRow: Int
        let amount: AmountReader.Amount
        let value: Decimal
        /// 0 to 1, for what else was found in the row.
        let share: Double
        let confidence: Double
        let box: CGRect
    }

    /// "Bar Italia" is a shop. "Bar 10,00" is cash.
    private static let shopWords = ["bar", "cash", "item", "items", "net", "points"]

    /// Not a name of a shop.
    static func isAboutAmounts(_ text: String) -> Bool {
        let words = TotalWords.dueWords + TotalWords.totalWords + TotalWords.weakWords + TotalWords.otherWords
        return text.has(words.filter { !shopWords.contains($0) })
    }

    static func totals(_ rows: [ReceiptRow]) -> [Candidate<Decimal>] {
        let lines = ranked(rows)
        let ranked = lines.filter { $0.kind == .due || $0.kind == .total }
        // "Total 5" next to "Total 120.00" counts things.
        let hasCents = ranked.contains { $0.amount.hasDecimals }
        let totals = ranked.filter { $0.amount.hasDecimals || !hasCents }
        // Without its word, the total is most often the largest amount.
        let largest = lines.filter { $0.kind == .unknown }.map(\.value).max()
        let highest = totals.map(\.value).max()
        let due = totals.filter { $0.kind == .due }
        let first = due.isEmpty ? totals : due
        // The lines name different amounts, or something after the total can still change it.
        let isInDoubt = Set(first.map(\.value)).count > 1 || (first.map(\.value).max() ?? 0) < (highest ?? 0)
            || LaterLines(rows).canChange(first.map {
                LaterLines.Total(row: $0.row, amountRow: $0.amountRow, amount: $0.amount)
            })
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
            case .unknown, .weak: isHighest ? 0.48 : 0.3
            }
            return Candidate(value: line.value, score: points * line.share * line.confidence, box: line.box)
        })
    }

    /// "Amount" is the total only on a paper without a better word, and without a total that is money back.
    private static func ranked(_ rows: [ReceiptRow]) -> [Line] {
        let lines = rows.indices.flatMap { lines(at: $0, in: rows) }
        let isNamed = lines.contains { $0.kind == .due || $0.kind == .total }
            || rows.contains { [.due, .total].contains(kind($0.text)) && DigitText.isNegative($0.text) }
        return lines.map { line in
            var line = line
            if line.kind == .weak { line.kind = isNamed ? .unknown : .total }
            return line
        }
    }

    private static func kind(_ text: String) -> Kind {
        let isTotal = text.has(TotalWords.dueWords + TotalWords.totalWords)
        if isTotal, text.has(TotalWords.withWords), !text.has(TotalWords.withoutWords) { return .due }
        if text.has(TotalWords.otherWords) { return .other }
        if text.has(TotalWords.dueWords) { return .due }
        if isTotal { return text.has(TotalWords.handedOverWords) ? .weak : .total }
        return text.has(TotalWords.weakWords) && !text.has(TotalWords.handedOverWords) ? .weak : .unknown
    }

    private static func lines(at index: Int, in rows: [ReceiptRow]) -> [Line] {
        let kind = kind(rows[index].text)
        let isTotal = kind != .other && kind != .unknown
        var place = index
        // The word stands over its amount.
        if isTotal, !rows[index].text.contains(where: \.isNumber), index + 1 < rows.count,
           isOnlyAmount(rows[index + 1].text) { place = index + 1 }
        let source = rows[place]
        // "TOTAL ------45.00": a line to fill the space, not a minus.
        let text = source.text.replacing(/-{2,}/, with: " ")
        // Money back is no payment, and is left out.
        guard !DigitText.isNegative(text) else { return [] }
        let found = amounts(in: text)
        let withCents = found.filter(\.hasDecimals)
        // The last one: before it there may be a count of things. In Arabic the count is behind it, without cents.
        guard let last = withCents.last ?? found.last, isTotal || last.hasDecimals else { return [] }
        let isOdd = isTotal && (DigitText.mayBeNegative(text) || !isPlain(rows[index].text))
        let isDoubtful = !last.isCertain || isOdd
        let confidence = min(rows[index].confidence, source.confidence)
        func line(_ value: Decimal, _ share: Double) -> Line {
            Line(
                kind: kind, row: index, amountRow: place, amount: last, value: value,
                share: isDoubtful ? share * 0.6 : share, confidence: confidence, box: source.box
            )
        }
        guard isTotal else { return [line(last.value, 1)] }
        if let joined = last.joined { return [line(joined, 1), line(last.value, 0.95)] }
        let others = Set(withCents.map(\.value)).subtracting([last.value])
        return [line(last.value, others.isEmpty ? 1 : 0.8)] + others.map { line($0, 0.75) }
    }

    /// Nothing but words for a total, a currency and numbers.
    private static func isPlain(_ text: String) -> Bool {
        // "Total 100.00 +14%". Tax that is in it says so.
        if text.contains("%"), !text.has(TotalWords.withWords) { return false }
        // "Balance due" is a total. A balance alone is what is left on a card.
        if text.has(["balance"]), !text.has(["balance due"]) { return false }
        // "3 x $15.00" is a price.
        if text.has(TotalWords.taxTotalWords) || text.has(["x"]) { return false }
        let hasCurrency = !CurrencyReader.currencies(in: text).isEmpty
        return text.lowercased().split { !$0.isLetter }.map(String.init).allSatisfy { word in
            TotalWords.plain.contains(word) || !CurrencyReader.currencies(in: word).isEmpty
                || (hasCurrency && (word.count == 1 || word == "le"))
        }
    }

    /// Brackets behind an amount hold the same amount in another currency, or the tax in it.
    private static func amounts(in text: String) -> [AmountReader.Amount] {
        let outside = AmountReader.amounts(in: text.replacing(/\([^()]*\)/, with: " ")).filter { $0.value > 0 }
        if outside.contains(where: \.hasDecimals) { return outside }
        return AmountReader.amounts(in: text).filter { $0.value > 0 }
    }

    /// One amount with cents and at most its currency.
    private static func isOnlyAmount(_ text: String) -> Bool {
        let amounts = AmountReader.amounts(in: text)
        guard amounts.count == 1, amounts[0].hasDecimals, DigitText.tokens(in: text).count == 1 else { return false }
        let letters = text.count(where: \.isLetter)
        return letters == 0 || (letters <= 4 && !CurrencyReader.currencies(in: text).isEmpty)
    }
}
