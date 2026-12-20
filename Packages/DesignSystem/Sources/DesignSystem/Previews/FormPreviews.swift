import Core
import SwiftUI

private struct FormSamples: View {
    @State private var name = ""
    @State private var other = "Sara"

    var body: some View {
        VStack(spacing: DSSpacing.lg) {
            DSTextField(
                title: Text("ds.preview.field.title", bundle: .module),
                text: $name,
                error: Text("ds.preview.field.error", bundle: .module)
            )
            DSTextField(title: Text("ds.preview.field.title", bundle: .module), text: $other)
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.xs) {
                    Text("ds.preview.card.title", bundle: .module)
                        .font(DSFont.caption)
                        .foregroundStyle(DSColor.textSecondary)
                    AmountLabel(Money(amount: Decimal(124_805) / 10, currency: .egp))
                    AmountLabel(Money(amount: Decimal(-862) / 10, currency: .eur))
                }
            }
        }
    }
}

#Preview("Form: EN light") { FormSamples().dsPreview(.englishLight) }
#Preview("Form: AR dark") { FormSamples().dsPreview(.arabicDark) }
#Preview("Form: AR light") { FormSamples().dsPreview(.arabicLight) }
#Preview("Form: EN large text") { FormSamples().dsPreview(.englishLargeText) }
