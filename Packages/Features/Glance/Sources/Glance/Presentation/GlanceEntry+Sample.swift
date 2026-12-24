import Core
import Foundation

extension GlanceEntry {
    /// Made-up numbers for the widget gallery.
    static let sample: GlanceEntry = {
        let now = Date()
        let month = DateInterval(start: now.addingTimeInterval(-86400), duration: 30 * 86400)
        let made = [("Groceries", 72, "288"), ("Dining", 45, "90"), ("Transport", 30, "30")]
        let budgets = made.map { category, percent, spent in
            GlanceBudget(
                category: category, name: GlanceText(nil)("glance.sample.\(category)"),
                limit: Money(amount: (Decimal(string: spent) ?? 0) * 100 / Decimal(percent), currency: .eur),
                spent: Money(amount: Decimal(string: spent) ?? 0, currency: .eur), percent: percent, level: .fine
            )
        }
        return GlanceEntry(
            date: now,
            state: .shown(GlanceNumbers(
                total: Money(amount: 4_250, currency: .eur), monthSpending: Money(amount: 820, currency: .eur),
                budgets: budgets, month: month
            ), isOld: false),
            language: nil, savedAt: now
        )
    }()
}
