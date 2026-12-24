import Core
import Foundation
@testable import Budgets

func moment(_ text: String) -> Date { (try? Date(text, strategy: .iso8601)) ?? .distantPast }

func money(_ text: String, _ currency: Currency = .eur) -> Money {
    Money(decimalString: text, currency: currency) ?? Money(amount: 0, currency: currency)
}

func budget(_ category: String = "Groceries", _ limit: String = "100.00", _ currency: Currency = .eur, warnAt: Int = 80)
    -> Budget {
    Budget(category: category, limit: money(limit, currency), warnAt: warnAt)
}

func entry(
    _ amount: String, _ currency: Currency = .eur, on date: String = "2026-12-10T12:00:00Z",
    category: String = "Groceries"
) -> BudgetEntry {
    BudgetEntry(category: category, bookedAt: moment(date), amount: money(amount, currency))
}

func calendar(_ zone: String = "GMT") -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone) ?? .gmt
    return calendar
}

let december = BudgetMonth(containing: moment("2026-12-15T00:00:00Z"), calendar: calendar())

/// One dollar is half a euro. There is no rate for the rest.
let convert: CurrencyConverter = { money, currency in
    if money.currency == currency { return money }
    let isDollar = money.currency == .usd && currency == .eur
    return isDollar ? Money(amount: money.amount / 2, currency: .eur) : nil
}

func progress(_ spent: String, of limit: String = "100.00", warnAt: Int = 80) -> BudgetProgress {
    BudgetProgress(budget: budget("Groceries", limit, warnAt: warnAt), spent: money(spent))
}

func overview(_ items: [BudgetProgress], month: BudgetMonth = december, isComplete: Bool = true) -> BudgetOverview {
    BudgetOverview(month: month, items: items, isComplete: isComplete, isStale: false)
}
