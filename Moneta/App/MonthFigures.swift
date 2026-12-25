import Accounts
import Budgets
import Core
import Foundation
import Observation
import Reports

/// This month in a few numbers, for Home and for what may leave the app into widgets.
struct MonthNumbers {
    let total: (amount: Money, isConverted: Bool)?
    /// Nil when a transaction is missing, because the sum would be too small.
    let spending: (amount: Money, isConverted: Bool)?
    /// Nil when what was spent on them is not known.
    let budgets: [BudgetUse]?
    let month: DateInterval
}

/// The numbers that Home shows.
@MainActor
@Observable
final class MonthFigures {
    private(set) var spent: Money?
    /// The budget that is nearest to its limit.
    private(set) var fullest: BudgetUse?
    @ObservationIgnored private var month: DateInterval?

    /// - Parameter numbers: Nil when the bank could not be reached. The last ones stay, but not into another month.
    func show(_ numbers: MonthNumbers?, now: Date = Date()) {
        if let numbers {
            spent = numbers.spending?.amount
            fullest = numbers.budgets?.max { ($0.percent, $1.category) < ($1.percent, $0.category) }
            month = numbers.month
        } else if month.map({ now >= $0.end }) == true {
            (spent, fullest, month) = (nil, nil, nil)
        }
    }
}

extension UserSession {
    /// Nil when the bank could not be reached, also when there are saved rows.
    ///
    /// - Parameter timeZone: The month is always a Gregorian one, as for budgets and reports.
    func monthNumbers(now: Date = Date(), timeZone: TimeZone = .current) async -> MonthNumbers? {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        guard let month = calendar.dateInterval(of: .month, for: now),
              let history = try? await Self.reportHistory(accounts: accounts, transactions: transactions)(month.start),
              !history.isStale
        else { return nil }
        let uses = try? await budgets.use(inMonthOf: now)
        // A cancelled question is not an answer, and rows that became old in between are none either.
        guard !Task.isCancelled, uses?.isStale != true else { return nil }
        return MonthNumbers(
            total: await accounts.savedTotal(),
            spending: ReportsModule.spending(in: month, of: history) { AccountsModule.convert($0, to: .eur) },
            budgets: uses?.items, month: month
        )
    }

    func refreshFigures() async {
        let numbers = await monthNumbers()
        if !Task.isCancelled { figures.show(numbers) }
    }
}
