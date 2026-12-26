import DesignSystem
import SwiftUI

/// A decimal field for a limit. It keeps the text, so that a limit nobody can read is said and not left out in silence.
struct AmountField: View {
    let label: LocalizedStringKey
    @Binding var text: String

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.xs) {
            LabeledContent {
                TextField(text: $text, prompt: Text(verbatim: "0")) { Text(label, bundle: .module) }
                    .keyboardType(.decimalPad)
                    .multilineTextAlignment(.trailing)
                    .accessibilityHint(isUnreadable ? problem : Text(verbatim: ""))
            } label: {
                Text(label, bundle: .module)
            }
            if isUnreadable {
                Label { problem } icon: { Image(systemName: "exclamationmark.circle.fill") }
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.danger)
            }
        }
    }

    private var isUnreadable: Bool { TypedLimit(text) == .unreadable }

    private var problem: Text { Text("transactions.filter.amountInvalid", bundle: .module) }
}
