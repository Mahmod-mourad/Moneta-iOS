import DesignSystem
import SwiftUI

struct TransactionRow: View {
    let transaction: Transaction

    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric private var iconWidth = 28

    var body: some View {
        let style = CategoryStyle(transaction.category)
        // At accessibility sizes the amount goes under the name instead of squeezing it.
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: DSSpacing.xs))
            : AnyLayout(HStackLayout(spacing: DSSpacing.sm))
        layout {
            Image(systemName: style.systemImage)
                .frame(width: iconWidth)
                .foregroundStyle(DSColor.textSecondary)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text(verbatim: transaction.merchant)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textPrimary)
                style.title
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                SyncMarker(state: transaction.syncState)
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: DSSpacing.sm) }
            AmountLabel(transaction.amount, as: .movement)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
