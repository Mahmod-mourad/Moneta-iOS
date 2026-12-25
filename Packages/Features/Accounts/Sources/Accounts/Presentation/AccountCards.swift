import Core
import DesignSystem
import SwiftUI

/// What the person has in all accounts together.
struct PortfolioTotalView: View {
    let total: Money?

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            if let total {
                AmountLabel(total, as: .total)
                Text("accounts.total.title", bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textPrimary)
            } else {
                Text("accounts.total.unavailable", bundle: .module).font(DSFont.title)
            }
            Text("accounts.total.demoRates", bundle: .module)
                .font(DSFont.caption)
                .foregroundStyle(DSColor.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

/// Every account in one card. A tap shows its transactions.
struct AccountsCard: View {
    let accounts: [Account]
    let onSelect: (String) -> Void

    var body: some View {
        DSCard(ofRows: true) {
            VStack(spacing: 0) {
                ForEach(accounts) { account in
                    DSLinkRow(
                        Text(verbatim: account.name), detail: Text(account.kind.title, bundle: .module),
                        systemImage: account.kind.systemImage, action: { onSelect(account.id) },
                        value: { AmountLabel(account.balance) }
                    )
                    .accessibilityIdentifier("account.\(account.id)")
                    if account.id != accounts.last?.id { Divider() }
                }
            }
        }
    }
}

private extension AccountKind {
    var systemImage: String {
        switch self {
        case .current: "creditcard"
        case .travel: "airplane"
        case .savings: "banknote"
        case .other: "wallet.bifold"
        }
    }

    var title: LocalizedStringKey {
        switch self {
        case .current: "accounts.kind.current"
        case .travel: "accounts.kind.travel"
        case .savings: "accounts.kind.savings"
        case .other: "accounts.kind.other"
        }
    }
}
