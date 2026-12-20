import DesignSystem
import SwiftUI

/// Placeholder Transfer: the text field in its normal and error state, plus both
/// buttons. Module 4 replaces it with the real flow.
struct TransferScreen: View {
    @State private var recipient = ""
    @State private var broken = "A"

    var body: some View {
        ScrollView {
            VStack(spacing: DSSpacing.lg) {
                DSTextField(title: Text("transfer.field.title"), text: $recipient)
                DSTextField(
                    title: Text("transfer.field.title"),
                    text: $broken,
                    error: Text("transfer.field.error")
                )
                Text("common.sampleData")
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
                Button {} label: { Text("transfer.send") }
                    .buttonStyle(.ds(.primary))
                Button {} label: { Text("transfer.cancel") }
                    .buttonStyle(.ds(.secondary))
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
    }
}

#Preview("Transfer: EN light") { NavigationStack { TransferScreen() }.dsPreview(.englishLight) }
#Preview("Transfer: AR dark") { NavigationStack { TransferScreen() }.dsPreview(.arabicDark) }
