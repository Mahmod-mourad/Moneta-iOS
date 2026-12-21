import Core
import DesignSystem
import SwiftUI

struct PortfolioTotalCard: View {
    let total: Money?

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text("accounts.total.title", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                if let total {
                    AmountLabel(total)
                } else {
                    Text("accounts.total.unavailable", bundle: .module)
                        .font(DSFont.body)
                }
                Text("accounts.total.demoRates", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
            .accessibilityElement(children: .combine)
        }
    }
}

struct AccountCard: View {
    let account: Account

    var body: some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Label {
                    Text(verbatim: account.name)
                } icon: {
                    Image(systemName: account.kind.systemImage).accessibilityHidden(true)
                }
                .font(DSFont.body)
                Text(account.kind.title, bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                AmountLabel(account.balance)
            }
            .accessibilityElement(children: .combine)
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
