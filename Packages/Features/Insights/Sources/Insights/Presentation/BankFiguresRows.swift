import Core
import DesignSystem
import SwiftUI

struct BankHeading: View {
    let title: Text
    var category: String?
    var note: String?

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            HStack(spacing: DSSpacing.xs) {
                title
                if let category {
                    Text(verbatim: "·")
                    InsightsStrings.category(category)
                }
            }
            .font(DSFont.headline)
            if let note { Text(verbatim: note).font(DSFont.caption).foregroundStyle(DSColor.textSecondary) }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

struct BankRow: View {
    let name: Text
    var note: Text?
    let amount: Money
    var kind = AmountLabel.Kind.balance

    var body: some View {
        AdaptiveRow {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                name.font(DSFont.body)
                if let note { note.font(DSFont.caption).foregroundStyle(DSColor.textSecondary) }
            }
        } value: {
            AmountLabel(amount, as: kind)
        }
    }
}

/// One for each currency, because two currencies are never added up.
struct BankTotals: View {
    let title: String
    let totals: [Money]

    var body: some View {
        Divider()
        ForEach(totals, id: \.currency) { BankRow(name: InsightsStrings.text(title).bold(), amount: $0) }
    }
}

struct BankBudgetRows: View {
    let budgets: [BankBudget]
    @Environment(\.locale) private var locale

    var body: some View {
        BankHeading(title: Text("insights.bank.budgets", bundle: .module))
        ForEach(budgets.indices, id: \.self) { row(budgets[$0]) }
        if budgets.isEmpty { Text("insights.bank.noBudgets", bundle: .module).font(DSFont.body) }
    }

    private func row(_ budget: BankBudget) -> some View {
        let (spent, limit) = (budget.spent.formatted(locale: locale), budget.limit.formatted(locale: locale))
        return AdaptiveRow {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                InsightsStrings.category(budget.category).font(DSFont.body)
                Text("insights.bank.used \(spent) \(limit)", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
        } value: {
            if let left = budget.left { self.left(left) }
        }
    }

    /// In words too, because a colour alone would not say it.
    private func left(_ left: Money) -> some View {
        let amount = (left.isNegative ? left.negated : left).formatted(locale: locale)
        let text = left.isNegative
            ? Text("insights.bank.over \(amount)", bundle: .module)
            : Text("insights.bank.left \(amount)", bundle: .module)
        return text.font(DSFont.body).foregroundStyle(left.isNegative ? DSColor.danger : DSColor.textPrimary)
    }
}

struct BankPaymentRows: View {
    let payments: BankPayments
    @Environment(\.locale) private var locale

    var body: some View {
        BankHeading(title: Text("insights.bank.found", bundle: .module))
        ForEach(payments.shown.indices, id: \.self) { index in
            let payment = payments.shown[index]
            BankRow(
                name: Text(verbatim: payment.merchant),
                note: Text(verbatim: note(payment)),
                amount: payment.amount,
                kind: .movement
            )
        }
        if payments.shown.isEmpty { Text("insights.bank.noPayments", bundle: .module).font(DSFont.body) }
        if let spent = payments.spent, payments.found > 1 { BankTotals(title: "insights.bank.sum", totals: spent) }
        Group {
            if payments.shown.count < payments.found {
                Text("insights.bank.newest \(payments.shown.count) \(payments.found)", bundle: .module)
            }
            if payments.spent == nil { Text("insights.bank.incomplete", bundle: .module) }
        }
        .font(DSFont.caption)
        .foregroundStyle(DSColor.textSecondary)
    }

    private func note(_ payment: BankPayment) -> String {
        InsightsStrings.categoryName(payment.category, locale: locale) + " · " + payment.day.asBankDay(in: locale)
    }
}
