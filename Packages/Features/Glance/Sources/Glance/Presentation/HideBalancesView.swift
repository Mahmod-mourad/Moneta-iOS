import DesignSystem
import SwiftUI

struct HideBalancesView: View {
    @Bindable var viewModel: GlanceModule

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Text("glance.setting.heading", bundle: .module)
                .font(DSFont.headline)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            DSCard {
                Toggle(isOn: $viewModel.hidesBalances) {
                    VStack(alignment: .leading, spacing: DSSpacing.xs) {
                        Text("glance.setting.title", bundle: .module)
                            .font(DSFont.body)
                            .foregroundStyle(DSColor.textPrimary)
                        Text("glance.setting.subtitle", bundle: .module)
                            .font(DSFont.caption)
                            .foregroundStyle(DSColor.textSecondary)
                    }
                }
                .frame(minHeight: DSTarget.minimum)
                .accessibilityLabel(Text("glance.setting.title", bundle: .module))
                .accessibilityHint(Text("glance.setting.subtitle", bundle: .module))
                .accessibilityIdentifier("glance.hide.toggle")
            }
        }
    }
}
