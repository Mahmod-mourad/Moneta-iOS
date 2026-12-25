import Foundation

/// What stands after the total. A total is only clear when every amount after it fits: the same amount again, more cash
/// with its change, or the tax in it. A list of words for vouchers would never be complete.
struct LaterLines {
    /// One of the totals that were found.
    struct Total {
        /// The row of its word.
        let row: Int
        /// The row of the amount. It is the total itself, and no payment.
        let amountRow: Int
        let amount: AmountReader.Amount
    }

    private let rows: [ReceiptRow]

    init(_ rows: [ReceiptRow]) { self.rows = rows }

    func canChange(_ totals: [Total]) -> Bool {
        guard let last = totals.max(by: { $0.row < $1.row }) else { return false }
        if rows.contains(where: { isAboutRefund($0.text) }) { return true }
        let later = rows[(last.amountRow + 1)...].map(\.text)
        if later.contains(where: comesOnTop) { return true }
        let total = last.amount.joined ?? last.amount.value
        let change = later.filter { $0.has(TotalWords.changeWords) }.flatMap { values($0) }
        let others = later.filter { !$0.has(TotalWords.changeWords) }
        let lines = others.map { (text: $0, values: values($0, onlyCents: last.amount.hasDecimals)) }
            .filter { !$0.values.isEmpty }

        /// The total itself, or what was handed over when change came back.
        func isPayment(_ value: Decimal) -> Bool { change.isEmpty ? value == total : change.contains(value - total) }
        func fits(_ text: String, _ values: [Decimal]) -> Bool {
            if DigitText.isNegative(text) { return false }
            let rest = values.filter { $0 != total && !isPayment($0) }
            return rest.isEmpty || (isAboutTax(text) && rest.allSatisfy { $0 < total })
        }
        guard lines.allSatisfy({ fits($0.text, $0.values) }) else { return true }
        let isPaid = lines.contains { line in
            // "Net 42.06, tax 2.94" in one line with a total of 45.00 shows as well that the tax is in it.
            if isAboutTax(line.text) {
                return Set(line.values).subtracting([total]).reduce(0, +) == total
            }
            return line.values.contains(where: isPayment)
        }
        // Tax below a total is in it or comes on top. When the same amount was paid, or the line says so, it is in it.
        let saysWithTax = rows[last.row].text.has(TotalWords.withWords)
        let hasTax = lines.contains { isAboutTax($0.text) && !(saysWithTax && isPlainTax($0.text)) }
        return (!isPaid && (hasTax || !change.isEmpty)) || addsUp(total, others)
    }

    /// Tax, the amount before tax, or a table of both.
    private func isAboutTax(_ text: String) -> Bool {
        text.has(TotalWords.taxWords + TotalWords.netWords) || isTaxTable(text)
    }

    /// "Including tax" is about this one, and not about a city tax.
    private func isPlainTax(_ text: String) -> Bool {
        text.has(TotalWords.valueAddedWords) || !text.lowercased().split { !$0.isLetter }.map(String.init)
            .contains { !TotalWords.plain.contains($0) && CurrencyReader.currencies(in: $0).isEmpty }
    }

    /// "Plus 19% VAT" says that more has to be paid, also when it does not say how much.
    private func comesOnTop(_ text: String) -> Bool {
        // "+ VAT" and "+19% MwSt". A phone number has a plus as well.
        let hasPlus = text.contains(/\+\s*(\d{1,2}([.,]\d+)?\s*%|\p{L})/)
        return (hasPlus || text.has(TotalWords.onTopWords)) && (text.contains("%") || isAboutTax(text))
            && !AmountReader.magnitudes(in: text).contains(where: \.hasDecimals)
    }

    /// "A 7% 2,94 45,00 42,06", with its words in the line above.
    private func isTaxTable(_ text: String) -> Bool { text.contains("%") && !text.contains(/\p{L}{2}/) }

    /// The paper of a return often has no minus. "No refund without receipt" is a rule of the shop.
    private func isAboutRefund(_ text: String) -> Bool {
        text.has(TotalWords.refundWords)
            && (!text.has(TotalWords.policyWords) || AmountReader.magnitudes(in: text).contains(where: \.hasDecimals))
    }

    /// Later numbers without cents are often codes, but not when they add up: "Paid 50" and "Rest 50", or "Tip 5" and
    /// "Cash 50" below 45.
    private func addsUp(_ total: Decimal, _ others: [String]) -> Bool {
        let lines = others.filter { !isAboutTax($0) }.map { values($0) }
        return lines.indices.contains { first in
            lines[(first + 1)...].joined().contains { second in
                lines[first].contains { $0 + second == total || $0 + total == second }
            }
        }
    }

    private func values(_ text: String, onlyCents: Bool = false) -> [Decimal] {
        // A code has neither a currency nor a minus, and does not say that it has to be paid.
        let onlyCents = onlyCents && CurrencyReader.currencies(in: text).isEmpty
            && !DigitText.isNegative(text) && !text.has(TotalWords.dueWords)
        return AmountReader.magnitudes(in: text).filter { $0.value > 0 && ($0.hasDecimals || !onlyCents) }.map(\.value)
    }
}
