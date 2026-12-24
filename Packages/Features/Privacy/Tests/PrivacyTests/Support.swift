import Core
import Foundation
@testable import Privacy

func moment(_ text: String) -> Date { (try? Date(text, strategy: .iso8601)) ?? .distantPast }

func transaction(_ id: String, _ amount: String, _ currency: Currency = .eur, merchant: String = "Rewe")
    -> PersonalData.Transaction {
    PersonalData.Transaction(
        id: id, accountID: "acc_main", bookedAt: moment("2026-12-02T10:30:00Z"),
        texts: .init(
            merchant: merchant, description: "Card payment 4711", note: "Paid by Sam", tags: ["family", "عيد"]
        ),
        category: .init(name: "Groceries", title: "Lebensmittel"), amount: money(amount, currency)
    )
}

func money(_ amount: String, _ currency: Currency = .eur) -> Money {
    Money(decimalString: amount, currency: currency) ?? Money(amount: 0, currency: currency)
}

func sample(_ transactions: [PersonalData.Transaction], isComplete: Bool = true, isStale: Bool = false)
    -> PersonalData {
    PersonalData(
        profile: .init(name: "Layla Hassan", email: "demo@moneta.test", memberSince: moment("2023-03-14T00:00:00Z")),
        accounts: [.init(id: "acc_main", name: "Main Account", kind: "current", balance: money("4820.35"))],
        transactions: transactions,
        budgets: [.init(category: .init(name: "Rent", title: "Miete"), limit: money("1200.00", .aed), warnAt: 85)],
        receipts: [.init(
            transactionID: "t1", merchant: "Café Roma", total: money("10.66", .usd),
            date: moment("2026-12-02T12:00:00Z"), addedAt: moment("2026-12-03T08:00:00Z")
        )],
        isComplete: isComplete, isStale: isStale,
        settings: ["language": "de"], usageCounts: ["2026-12-02": ["screen.home": 3]]
    )
}
