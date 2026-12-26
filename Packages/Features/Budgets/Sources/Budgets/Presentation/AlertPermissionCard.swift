import DesignSystem
import SwiftUI
import UIKit

/// Offers alerts, or says how to allow them again. Gone once they are allowed.
struct AlertPermissionCard: View {
    let viewModel: AlertsViewModel
    @Environment(\.openURL) private var openURL

    var body: some View {
        switch viewModel.permission {
        case .notAsked:
            card("budgets.permission.offer", "budgets.permission.turnOn", "budgets.alerts.turnOn") {
                Task { await viewModel.turnOn() }
            }
        case .denied:
            card("budgets.permission.denied", "budgets.permission.openSettings", "budgets.alerts.openSettings") {
                if let url = URL(string: UIApplication.openNotificationSettingsURLString) { openURL(url) }
            }
        case .allowed, nil: EmptyView()
        }
    }

    private func card(
        _ text: LocalizedStringKey, _ action: LocalizedStringKey, _ identifier: String,
        _ handler: @escaping () -> Void
    ) -> some View {
        DSCard {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                HStack(alignment: .firstTextBaseline, spacing: DSSpacing.sm) {
                    Image(systemName: "bell").accessibilityHidden(true)
                    Text(text, bundle: .module)
                }
                .font(DSFont.body)
                .foregroundStyle(DSColor.textPrimary)
                Button(action: handler) { Text(action, bundle: .module) }
                    .buttonStyle(.ds(.secondary))
                    .accessibilityIdentifier(identifier)
            }
        }
    }
}
