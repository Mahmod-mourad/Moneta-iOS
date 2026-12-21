import DesignSystem
import SwiftUI

struct TransactionRow: View {
    let transaction: Transaction

    var body: some View {
        let style = CategoryStyle(transaction.category)
        HStack(spacing: DSSpacing.sm) {
            Image(systemName: style.systemImage)
                .frame(width: 28)
                .foregroundStyle(DSColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text(verbatim: transaction.merchant)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textPrimary)
                style.title
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
            Spacer(minLength: DSSpacing.sm)
            AmountLabel(transaction.amount)
        }
        .accessibilityElement(children: .combine)
    }
}
