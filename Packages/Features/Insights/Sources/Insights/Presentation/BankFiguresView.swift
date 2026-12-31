import Core
import DesignSystem
import SwiftUI

/// What the bank looked up, in the rows that the rest of the app has for amounts.
struct BankFiguresView: View {
    let figures: BankFigures
    @Environment(\.locale) private var locale

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                switch figures {
                case let .balances(accounts, totals): balances(accounts, totals: totals)
                case let .spending(spending): self.spending(spending)
                case let .comparison(comparison): self.comparison(comparison)
                case let .budgets(budgets): BankBudgetRows(budgets: budgets)
                case let .payments(payments): BankPaymentRows(payments: payments)
                case let .help(pages): help(pages)
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("insights.bank.figures")
    }

    @ViewBuilder
    private func balances(_ accounts: [BankAccountBalance], totals: [Money]) -> some View {
        BankHeading(title: Text("insights.bank.balances", bundle: .module))
        ForEach(accounts.indices, id: \.self) {
            BankRow(name: Text(verbatim: accounts[$0].name), amount: accounts[$0].balance)
        }
        if accounts.count > totals.count { BankTotals(title: "insights.bank.total", totals: totals) }
    }

    @ViewBuilder
    private func spending(_ spending: BankSpending) -> some View {
        BankHeading(
            title: Text("insights.bank.spent", bundle: .module), category: spending.category, note: days(spending.days)
        )
        ForEach(spending.byCategory.indices, id: \.self) { index in
            let each = spending.byCategory[index]
            let payments = Text("insights.bank.payments \(each.payments)", bundle: .module)
            // The heading names the category already when there is only one.
            if spending.category == nil {
                BankRow(name: InsightsStrings.category(each.category), note: payments, amount: each.amount)
            } else {
                BankRow(name: payments, amount: each.amount)
            }
        }
        if spending.byCategory.count > spending.totals.count {
            BankTotals(title: "insights.bank.total", totals: spending.totals)
        }
        if spending.byCategory.isEmpty { Text("insights.bank.nothing", bundle: .module).font(DSFont.body) }
    }

    @ViewBuilder
    private func comparison(_ comparison: BankComparison) -> some View {
        BankHeading(title: Text("insights.bank.compared", bundle: .module), category: comparison.category)
        ForEach(comparison.spent.indices, id: \.self) { index in
            let pair = comparison.spent[index]
            BankRow(name: Text(verbatim: days(comparison.first)), amount: pair.first)
            BankRow(name: Text(verbatim: days(comparison.second)), amount: pair.second)
            if let difference = pair.difference {
                BankRow(name: Text("insights.bank.difference", bundle: .module), amount: difference)
            }
        }
        if comparison.spent.isEmpty { Text("insights.bank.nothing", bundle: .module).font(DSFont.body) }
    }

    @ViewBuilder
    private func help(_ pages: [BankHelpPage]) -> some View {
        BankHeading(title: Text("insights.bank.help", bundle: .module))
        ForEach(pages.indices, id: \.self) { index in
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text(verbatim: pages[index].title).font(DSFont.headline)
                Text(verbatim: pages[index].text.withIsolatedNumbers)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
    }

    private func days(_ days: BankDays) -> String {
        "\(days.first.asBankDay(in: locale)) – \(days.last.asBankDay(in: locale))"
    }
}

extension Date {
    /// The bank sends days without a time, and they are kept at midnight in GMT.
    func asBankDay(in locale: Locale) -> String {
        formatted(Date.FormatStyle(locale: locale, timeZone: .gmt).day().month().year())
    }
}
