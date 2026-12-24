import Core
import Foundation
@testable import Insights

let utc: Calendar = {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = .gmt
    return calendar
}()

func day(_ text: String) -> Date {
    (try? Date.ISO8601FormatStyle().year().month().day().parse(text)) ?? .distantPast
}

func entry(
    _ id: String, _ date: String, _ amount: String, _ category: String = "Dining",
    merchant: String = "Cafe", currency: Currency = .eur
) -> LedgerEntry {
    LedgerEntry(
        id: id, accountID: "a", bookedAt: day(date), merchant: merchant, category: category,
        amount: Money(decimalString: amount, currency: currency) ?? Money(amount: 0, currency: currency)
    )
}

let context = QuestionContext(merchants: ["Carrefour"], accounts: [LedgerAccount(id: "a", name: "Savings")])

struct OneRowLedger: LedgerRepository {
    func ledger(since date: Date) async throws -> Ledger {
        Ledger(entries: [entry("1", "2026-12-02", "-4.00", merchant: "Carrefour")], isComplete: true, isStale: false)
    }
    func accounts() async throws -> [LedgerAccount] { [] }
}
