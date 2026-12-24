import DesignSystem
import SwiftUI

struct AISettingView: View {
    let viewModel: AISettingViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: DSSpacing.md) {
            Text("insights.ai.heading", bundle: .module)
                .font(DSFont.headline)
                .foregroundStyle(DSColor.textPrimary)
                .accessibilityAddTraits(.isHeader)
            DSCard {
                VStack(alignment: .leading, spacing: DSSpacing.sm) {
                    toggle
                    if viewModel.isOn, let reason = InsightsStrings.statusKey(viewModel.setting.status) {
                        InsightsStrings.text(reason).font(DSFont.caption).foregroundStyle(DSColor.textPrimary)
                    }
                }
            }
        }
        .onAppear { viewModel.reload() }
    }

    private var toggle: some View {
        Toggle(isOn: Binding(get: { viewModel.isOn }, set: viewModel.setOn)) {
            VStack(alignment: .leading, spacing: DSSpacing.xs) {
                Text("insights.ai.title", bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
                Text("insights.ai.subtitle", bundle: .module)
                    .font(DSFont.caption)
                    .foregroundStyle(DSColor.textSecondary)
            }
        }
        .frame(minHeight: DSTarget.minimum)
        .accessibilityIdentifier("insights.ai.toggle")
    }
}
