import AppIntents
import Glance
import SwiftUI
import WidgetKit

@main
struct MonetaWidgets: WidgetBundle {
    var body: some Widget {
        BalanceWidget()
        BudgetWidget()
        BudgetAccessoryWidget()
    }
}

struct BalanceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "balance", provider: GlanceProvider(folder: GlanceModule.sharedFolder)) {
            BalanceWidgetView(entry: $0)
        }
        .configurationDisplayName("widget.balance.name")
        .description("widget.balance.description")
        .supportedFamilies([.systemSmall, .systemMedium])
        // Both show amounts, and these places can be seen on a locked phone.
        .disfavoredLocations([.lockScreen, .standBy], for: [.systemSmall, .systemMedium])
    }
}

struct BudgetWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "budgets", provider: GlanceProvider(folder: GlanceModule.sharedFolder)) {
            BudgetWidgetView(entry: $0) { warnings, title in
                Button(intent: MarkSeenIntent(warnings)) { title }
            }
        }
        .configurationDisplayName("widget.budgets.name")
        .description("widget.budgets.description")
        .supportedFamilies([.systemSmall, .systemMedium])
        // Both show amounts, and these places can be seen on a locked phone.
        .disfavoredLocations([.lockScreen, .standBy], for: [.systemSmall, .systemMedium])
    }
}

struct BudgetAccessoryWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "budget-left", provider: GlanceProvider(folder: GlanceModule.sharedFolder)) {
            BudgetAccessoryView(entry: $0)
        }
        .configurationDisplayName("widget.left.name")
        .description("widget.left.description")
        .supportedFamilies([.accessoryInline, .accessoryCircular])
    }
}

/// The button in the budgets widget. It changes only what this widget shows, so it needs neither the app nor the
/// person's face. The system loads the widget again after it.
struct MarkSeenIntent: AppIntent {
    static let title: LocalizedStringResource = "widget.seen.title"
    /// Means nothing outside the widget.
    static let isDiscoverable = false

    @Parameter(title: "widget.seen.title") var warnings: [String]

    init() {}

    init(_ warnings: [String]) { self.warnings = warnings }

    func perform() async throws -> some IntentResult {
        try GlanceModule.markSeen(warnings)
        return .result()
    }
}
