import Auth
import DesignSystem
import Glance
import Observability
import Receipts
import Settings
import SwiftUI

/// The tab bar and one `NavigationStack` per tab. Also applies the chosen language to
/// the whole tree, so every screen follows the in-app language switch.
struct RootTabView: View {
    @Bindable var router: AppRouter
    let settings: SettingsModule
    let auth: AuthModule
    let session: UserSession
    let flags: FeatureFlags
    let telemetry: Telemetry
    let glance: GlanceModule
    /// Tells widgets what to show.
    let publish: () async -> Void
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        TabView(selection: $router.selectedTab) {
            ForEach(AppTab.allCases) { tab in
                Tab(value: tab) {
                    NavigationStack(path: router.path(for: tab)) {
                        content(for: tab)
                            .navigationTitle(tab.title(locale: settings.locale))
                            .navigationDestination(for: Route.self, destination: destination)
                    }
                } label: {
                    Label { tab.title } icon: { Image(systemName: tab.systemImage) }
                }
                .badge(tab == .transfer && session.transfers.needsAttention ? Text(verbatim: "!") : nil)
            }
        }
        .onChange(of: router.selectedTab, initial: true) { _, tab in session.counts.count(AnalyticsEvent(tab)) }
        // Also on the first launch, for what was left unsent the last time. A run may bring payments and categories.
        .task(id: scenePhase == .active) {
            guard scenePhase == .active else { return }
            await session.triggers.syncAndWatch {
                await session.budgets.checkAlerts()
                await publish()
            }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .background else { return }
            Task { await session.scheduleBackgroundSync() }
            // Widgets are looked at when the app is left, so this is the moment that counts.
            Task { await publish() }
        }
        .task { await session.triggers.watchConnectivity() }
        .task { await session.transfers.settleUnanswered() }
        .task(id: router.pending) { await router.applyPending(isBusy: Self.isSheetOpen) }
        .environment(\.hidesAmounts, glance.hidesBalances)
        .environment(\.locale, settings.locale)
        .environment(\.layoutDirection, settings.layoutDirection)
    }

    private static func isSheetOpen() -> Bool {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.flatMap(\.windows)
            .contains { $0.rootViewController?.presentedViewController != nil }
    }

    /// The sample loading and error screens are a design-system demo. They stay in debug builds.
    @ViewBuilder private var sampleLinks: some View {
        #if DEBUG
        SampleStateLinks { router.push($0, on: .home) }
        #else
        EmptyView()
        #endif
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            session.accounts.makeHome(
                header: auth.makeProfileCard(),
                footer: VStack(spacing: DSSpacing.md) {
                    session.budgets.makeEntry { router.push(.budgets, on: .home) }
                    session.reports.makeEntry { router.push(.reports, on: .home) }
                    if flags.isOn(.askMoneta) {
                        session.insights.makeEntry {
                            session.counts.count(.screen(.ask))
                            router.push(.ask, on: .home)
                        }
                    }
                    sampleLinks
                },
                onRefresh: { await auth.refreshProfile() }
            )
        case .transactions:
            session.transactions.makeList { router.push(.transaction($0), on: .transactions) }
                .toolbar {
                    ToolbarItem(placement: .topBarLeading) {
                        session.receipts.makeEntry { router.push(.receipts, on: .transactions) }
                    }
                }
        case .transfer: session.transfers.makeFlow()
        case .settings:
            settings.makeView {
                if flags.usesModel { session.insights.makeSettingsSection() }
                glance.makeSettingsSection()
                session.privacy.makeEntry { router.push(.privacy, on: .settings) }
                auth.makeAccountSection()
            }
        }
    }

    @ViewBuilder
    private func budgetScreen(_ route: Route) -> some View {
        switch route {
        case let .budget(category): budgetDetail(category)
        case .budgetAlerts: session.budgets.makeAlertSettings()
        default: budgetList
        }
    }

    private var budgetList: some View {
        session.budgets.makeList(
            onSelect: { router.push(.budget($0), on: .home) },
            onAlertSettings: { router.push(.budgetAlerts, on: .home) }
        )
    }

    private func budgetDetail(_ category: String) -> some View {
        session.budgets.makeDetail(category: category) { month in
            session.transactions.show(category: category, since: month)
            router.showRoot(of: .transactions)
        }
    }

    private func transactionDetail(_ id: String) -> some View {
        session.transactions.makeDetail(id: id) { row in
            VStack(spacing: DSSpacing.md) {
                suggestion(for: row.merchant, id: row.id, category: row.category)
                session.receipts.makeSection(for: ReceiptTransaction(row))
            }
        }
    }

    @ViewBuilder
    private func figures(_ route: Route) -> some View {
        // Charts and answers are about amounts and nothing else.
        if glance.hidesBalances {
            HiddenAmountsView()
        } else if route == .reports {
            session.reports.makeScreen()
        } else {
            session.insights.makeAskScreen()
        }
    }

    @ViewBuilder
    private func suggestion(for merchant: String, id: String, category: String) -> some View {
        if flags.isOn(.categorySuggestions) {
            session.insights.makeSuggestion(
                transactionID: id, merchant: merchant, category: category,
                accept: { try await session.transactions.setCategory($0, for: id) }
            )
            .id(merchant)
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .loadingSample: LoadingSampleScreen()
        case .errorSample: ErrorSampleScreen()
        case .diagnostics:
            #if DEBUG
            DiagnosticsScreen(flags: flags, counts: session.counts, health: telemetry.health)
            #else
            EmptyView()
            #endif
        case let .transaction(id): transactionDetail(id)
        case .budgets, .budget, .budgetAlerts: budgetScreen(route)
        case .reports, .ask: figures(route)
        case .receipts:
            session.receipts.makeList { suggestion(for: $0, id: $1.id, category: $1.category) }
        case let .noteOnNewest(note, id):
            session.transactions.makeNewestDetail(noteToAdd: router.wasOffered(id) ? nil : note) {
                router.markOffered(id)
            }
            .id(id)
        case .privacy: session.privacy.makeScreen { auth.makeDeleteAccount() }
        }
    }
}
