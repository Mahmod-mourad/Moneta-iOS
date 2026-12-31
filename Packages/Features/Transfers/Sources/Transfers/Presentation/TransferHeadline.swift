import DesignSystem
import SwiftUI

/// What became of a transfer, in one sentence.
struct TransferHeadline: View {
    private let icon: String
    private let title: LocalizedStringKey
    private let detail: LocalizedStringKey?
    private let color: Color

    init(_ icon: String, _ title: LocalizedStringKey, _ detail: LocalizedStringKey?, _ color: Color) {
        self.icon = icon
        self.title = title
        self.detail = detail
        self.color = color
    }

    /// For a transfer that the bank has.
    init(_ status: TransferStatus) {
        switch status {
        case .pending:
            self.init("clock", "transfers.result.pending", "transfers.result.pending.detail", DSColor.textPrimary)
        case .completed:
            self.init("checkmark.circle.fill", "transfers.result.completed", nil, DSColor.success)
        case .failed:
            self.init(
                "xmark.octagon.fill", "transfers.result.declined", "transfers.result.declined.detail", DSColor.danger
            )
        }
    }

    var body: some View {
        VStack(spacing: DSSpacing.sm) {
            Image(systemName: icon).font(.largeTitle).foregroundStyle(color).accessibilityHidden(true)
            Text(title, bundle: .module).font(DSFont.title).multilineTextAlignment(.center)
            if let detail {
                Text(detail, bundle: .module)
                    .font(DSFont.body)
                    .foregroundStyle(DSColor.textSecondary)
                    .multilineTextAlignment(.center)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("transfer.result")
        .accessibilityAddTraits(.isHeader)
    }
}
