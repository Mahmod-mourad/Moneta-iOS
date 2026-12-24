import Core
import Foundation

/// Every number of a report is computed here.
enum ReportBuilder {
    /// One report for each currency that was used in the period or in the months of the chart, the most used one of
    /// the period first.
    static func reports(for scope: ReportScope, entries: [ReportEntry]) -> [Report] {
        let start = scope.historyStart
        let end = max(scope.period.end, scope.months.last ?? scope.period.end)
        let relevant = entries.filter { $0.bookedAt >= start && $0.bookedAt < end && EntryKind($0) != .transfer }
        return Dictionary(grouping: relevant, by: \.amount.currency)
            .map { currency, rows in
                let uses = rows.count { scope.period.contains($0.bookedAt) }
                return (report: report(for: scope, rows: rows, currency: currency), uses: uses, all: rows.count)
            }
            .sorted {
                ($0.uses, $0.all, $1.report.currency.rawValue) > ($1.uses, $1.all, $0.report.currency.rawValue)
            }
            .map(\.report)
    }

    private static func report(for scope: ReportScope, rows: [ReportEntry], currency: Currency) -> Report {
        let inPeriod = rows.filter { scope.period.contains($0.bookedAt) }
        let spent = inPeriod.filter { EntryKind($0) == .spending }
        let before = rows.filter { scope.previous.contains($0.bookedAt) && EntryKind($0) == .spending }
        return Report(
            currency: currency,
            period: scope.period,
            income: sum(inPeriod.filter { EntryKind($0) == .income }, currency),
            spending: sum(spent, currency),
            refunds: sum(inPeriod.filter { EntryKind($0) == .refund }, currency),
            previousSpending: before.isEmpty ? nil : sum(before, currency),
            isPreviousCut: scope.isPreviousCut,
            categories: slices(of: spent, by: \.category, currency),
            merchants: Array(slices(of: spent, by: \.merchant, currency).prefix(5)),
            days: dayTotals(spent, scope, currency),
            months: flows(rows, scope, currency),
            largest: Array(spent.sorted { ($0.amount.amount, $0.id) < ($1.amount.amount, $1.id) }.prefix(5))
        )
    }

    private static func sum(_ rows: [ReportEntry], _ currency: Currency) -> Money {
        Money(amount: rows.reduce(Decimal.zero) { $0 + abs($1.amount.amount) }, currency: currency).rounded()
    }

    private static func slices(
        of rows: [ReportEntry], by key: KeyPath<ReportEntry, String>, _ currency: Currency
    ) -> [Report.Slice] {
        let total = sum(rows, currency).amount
        return Dictionary(grouping: rows) { $0[keyPath: key] }
            .map { name, rows in
                let amount = sum(rows, currency)
                let share = total == 0 ? 0 : amount.amount / total
                return Report.Slice(name: name, amount: amount, count: rows.count, share: share)
            }
            .sorted { ($0.amount.amount, $1.name) > ($1.amount.amount, $0.name) }
    }

    private static func dayTotals(
        _ spent: [ReportEntry], _ scope: ReportScope, _ currency: Currency
    ) -> [Report.DayTotal] {
        let byDay = totals(spent, between: scope.days + [scope.period.end])
        var running = Decimal.zero
        return zip(scope.days, byDay).map { day, amount in
            running += amount
            return Report.DayTotal(day: day, total: Money(amount: running, currency: currency).rounded())
        }
    }

    private static func flows(_ rows: [ReportEntry], _ scope: ReportScope, _ currency: Currency) -> [Report.MonthFlow] {
        let income = totals(rows.filter { EntryKind($0) == .income }, between: scope.months)
        let spending = totals(rows.filter { EntryKind($0) == .spending }, between: scope.months)
        return scope.months.dropLast().enumerated().map { index, month in
            Report.MonthFlow(
                month: month,
                income: Money(amount: income[index], currency: currency).rounded(),
                spending: Money(amount: spending[index], currency: currency).rounded()
            )
        }
    }

    /// The sum of the sizes between each two neighbouring dates, which are sorted. Rows outside all of them are left out.
    private static func totals(_ rows: [ReportEntry], between dates: [Date]) -> [Decimal] {
        var totals = [Decimal](repeating: 0, count: max(dates.count - 1, 0))
        for row in rows {
            // Binary search: the number of dates that are not after the row.
            var (low, high) = (0, dates.count)
            while low < high {
                let middle = (low + high) / 2
                if dates[middle] <= row.bookedAt { low = middle + 1 } else { high = middle }
            }
            if totals.indices.contains(low - 1) { totals[low - 1] += abs(row.amount.amount) }
        }
        return totals
    }
}
