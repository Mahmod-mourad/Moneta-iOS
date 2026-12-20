import Core
import DesignSystem
import SwiftUI

/// Placeholder Home. Shows the money label and buttons that open the sample states.
/// Everything here is sample data and says so.
struct HomeScreen: View {
    let onShow: (Route) -> Void

    private let sampleBalance = Money(amount: Decimal(1_248_050) / 100, currency: .egp)
    private let sampleSpent = Money(amount: Decimal(-8620) / 100, currency: .egp)

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                DSCard {
                    VStack(alignment: .leading, spacing: DSSpacing.xs) {
                        Text("home.balance.title")
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                        AmountLabel(sampleBalance)
                        Text("home.spent.title")
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                            .padding(.top, DSSpacing.xs)
                        AmountLabel(sampleSpent)
                        Text("common.sampleData")
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                    }
                    .accessibilityElement(children: .combine)
                }
                Button { onShow(.loadingSample) } label: { Text("home.showLoading") }
                    .buttonStyle(.ds(.secondary))
                Button { onShow(.errorSample) } label: { Text("home.showError") }
                    .buttonStyle(.ds(.secondary))
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
    }
}

#Preview("Home: EN light") { NavigationStack { HomeScreen { _ in } }.dsPreview(.englishLight) }
#Preview("Home: AR dark") { NavigationStack { HomeScreen { _ in } }.dsPreview(.arabicDark) }
