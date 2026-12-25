import Foundation

/// What stands after the total. A total is only clear when every amount after it fits: the same amount again, cash with
/// its change, or the tax in it. A list of words for vouchers would never be complete.
struct LaterLines {
    /// One of the totals that were found.
    struct Total {
        let row: Int
        let amount: AmountReader.Amount
        /// With tax, or called "grand total" or "to pay".
        let isDue: Bool
    }

    private let rows: [ReceiptRow]

    init(_ rows: [ReceiptRow]) { self.rows = rows }

    func canChange(_ totals: [Total]) -> Bool {
        guard let last = totals.max(by: { $0.row < $1.row }) else { return false }
        let later = rows[(last.row + 1)...]
        let total = last.amount.joined ?? last.amount.value
        let change = later.filter { $0.text.has(TotalWords.changeWords) }.flatMap { values($0.text) }
        var isPaid = false
        var hasTax = false
        for text in later.map(\.text) where !text.has(TotalWords.changeWords) {
            // Numbers without cents can be a table or a telephone, unless the total has no cents either.
            let values = values(text, onlyCents: last.amount.hasDecimals)
            if values.isEmpty { continue }
            let isCash = text.has(TotalWords.cashWords) && values.contains { change.contains($0 - total) }
            if values.contains(total) || isCash { isPaid = true; continue }
            guard text.has(TotalWords.taxWords), !DigitText.isNegative(text) else { return true }
            hasTax = true
        }
        // Tax after a "total" is in it or comes on top. When the same amount was paid, it is in it.
        return (hasTax && !isPaid && !last.isDue) || isSplit(total, later)
    }

    /// Two later numbers that add up to the total, such as "Paid 50" and "Rest 50".
    private func isSplit(_ total: Decimal, _ later: ArraySlice<ReceiptRow>) -> Bool {
        let lines = later.filter { !$0.text.has(TotalWords.changeWords + TotalWords.taxWords) }.map { values($0.text) }
        return lines.indices.contains { first in
            lines[(first + 1)...].joined().contains { second in lines[first].contains { $0 + second == total } }
        }
    }

    private func values(_ text: String, onlyCents: Bool = false) -> [Decimal] {
        AmountReader.magnitudes(in: text).filter { $0.value > 0 && ($0.hasDecimals || !onlyCents) }.map(\.value)
    }
}
