import Core
import Foundation

struct ReceiptMatch: Identifiable, Equatable, Sendable {
    let transaction: ReceiptTransaction
    let isSameAmount: Bool
    var id: String { transaction.id }
}

/// Finds the transactions that a receipt may belong to. The person chooses.
enum ReceiptMatcher {
    /// A tip is added after the receipt is printed, so the bank may have taken a little more, and never less.
    private static let tip: Decimal = 0.2
    private static let most = 3

    /// - Parameter calendar: For whole days between the purchase and the booking.
    static func matches(
        for details: ReceiptDetails, in transactions: [ReceiptTransaction], calendar: Calendar
    ) -> [ReceiptMatch] {
        guard let total = details.total else { return [] }
        return transactions.compactMap { transaction -> (score: Double, match: ReceiptMatch)? in
            let amount = transaction.amount
            guard amount.isNegative, amount.currency == total.currency else { return nil }
            let more = -amount.amount - total.amount
            guard more >= 0, more <= total.amount * tip else { return nil }
            let isSame = more == 0
            let day = details.day?.date(in: calendar)
            guard let time = closeness(transaction.bookedAt, to: day, calendar) else { return nil }
            let hasSameShop = sharesWord(transaction.merchant, details.merchant)
            // Another amount is only worth showing when the shop is right.
            guard isSame || hasSameShop else { return nil }
            let score = (isSame ? 0.6 : 0.3) + time * 0.25 + (hasSameShop ? 0.15 : 0)
            return (score, ReceiptMatch(transaction: transaction, isSameAmount: isSame))
        }
        .sorted { ($0.score, $0.match.transaction.bookedAt) > ($1.score, $1.match.transaction.bookedAt) }
        .prefix(most).map(\.match)
    }

    /// Which transactions are worth loading.
    static func since(_ date: Date?, now: Date) -> Date {
        (date ?? now.addingTimeInterval(-30 * 86400)).addingTimeInterval(-2 * 86400)
    }

    /// 1 on the same day, less for each day the bank took. Nil when it cannot be this purchase.
    private static func closeness(_ booked: Date, to date: Date?, _ calendar: Calendar) -> Double? {
        guard let date else { return 0 }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: booked)
        ).day ?? .max
        // A day before happens with time zones.
        guard (-1...7).contains(days) else { return nil }
        return 1 - Double(abs(days)) / 8
    }

    private static func sharesWord(_ first: String, _ second: String) -> Bool {
        !words(first).isDisjoint(with: words(second))
    }

    private static func words(_ text: String) -> Set<String> {
        let plain = text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil)
        return Set(plain.split { !$0.isLetter }.filter { $0.count >= 3 }.map(String.init))
    }
}
