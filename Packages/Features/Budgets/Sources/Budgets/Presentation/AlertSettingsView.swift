import DesignSystem
import SwiftUI

/// What the person wants to be told, and when not.
struct AlertSettingsView: View {
    let viewModel: AlertsViewModel
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DSSpacing.md) {
                if viewModel.saveFailed { BudgetSaveFailed() }
                AlertPermissionCard(viewModel: viewModel)
                DSCard {
                    VStack(spacing: DSSpacing.sm) {
                        toggle("budgets.alerts.near", \.isNearOn, "budgets.alerts.near")
                        Divider()
                        toggle("budgets.alerts.reached", \.isReachedOn, "budgets.alerts.reached")
                    }
                }
                footer("budgets.alerts.footer")
                DSCard {
                    VStack(spacing: DSSpacing.sm) {
                        toggle("budgets.quiet.title", \.quietHours.isOn, "budgets.quiet")
                        if viewModel.settings.quietHours.isOn {
                            Divider()
                            time("budgets.quiet.from", \.quietHours.start)
                            time("budgets.quiet.until", \.quietHours.end)
                        }
                    }
                }
                footer("budgets.quiet.footer")
            }
            .padding(DSSpacing.md)
        }
        .background(DSColor.background)
        .budgetTitle("budgets.alerts.title")
        .announces("budgets.saveFailed", after: viewModel.failedSaves)
        .task(id: scenePhase == .active) { if scenePhase == .active { await viewModel.load() } }
    }

    private func footer(_ key: LocalizedStringKey) -> some View {
        Text(key, bundle: .module).font(DSFont.caption).foregroundStyle(DSColor.textSecondary)
    }

    private func toggle(
        _ key: LocalizedStringKey, _ choice: WritableKeyPath<AlertSettings, Bool>, _ identifier: String
    ) -> some View {
        Toggle(isOn: binding(choice)) {
            Text(key, bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
        }
        .tint(DSColor.accent)
        .frame(minHeight: DSTarget.minimum)
        .accessibilityIdentifier(identifier)
    }

    private func time(_ key: LocalizedStringKey, _ choice: WritableKeyPath<AlertSettings, Int>) -> some View {
        let minutes = binding(choice)
        return DatePicker(
            selection: Binding(
                get: { Self.date(minutes.wrappedValue) }, set: { minutes.wrappedValue = Self.minutes($0) }
            ),
            displayedComponents: .hourAndMinute
        ) {
            Text(key, bundle: .module).font(DSFont.body).foregroundStyle(DSColor.textPrimary)
        }
        .frame(minHeight: DSTarget.minimum)
        .environment(\.timeZone, .gmt)
    }

    private func binding<Value>(_ choice: WritableKeyPath<AlertSettings, Value>) -> Binding<Value> {
        Binding(get: { viewModel.settings[keyPath: choice] }, set: { value in
            Task { await viewModel.set(choice, to: value) }
        })
    }

    /// The picker wants a date. One in GMT, where no hour is ever skipped.
    private static func date(_ minutes: Int) -> Date { Date(timeIntervalSinceReferenceDate: Double(minutes) * 60) }

    private static func minutes(_ date: Date) -> Int {
        let minutes = Int(date.timeIntervalSinceReferenceDate / 60) % 1_440
        return minutes < 0 ? minutes + 1_440 : minutes
    }
}
