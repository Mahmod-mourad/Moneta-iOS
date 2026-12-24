import Auth
import DesignSystem
import Observability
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
            }
        }
        .onChange(of: router.selectedTab, initial: true) { _, tab in session.counts.count(AnalyticsEvent(tab)) }
        // Also on the first launch, for what was left unsent the last time.
        .task(id: scenePhase == .active) { if scenePhase == .active { await session.sync.sync() } }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background { Task { await BackgroundSync.schedule(for: session.sync) } }
        }
        .task { await session.triggers.watchConnectivity() }
        .environment(\.locale, settings.locale)
        .environment(\.layoutDirection, settings.layoutDirection)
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
        case .transfer: session.transfers.makeFlow()
        case .settings:
            settings.makeView {
                if flags.usesModel { session.insights.makeSettingsSection() }
                session.privacy.makeEntry { router.push(.privacy, on: .settings) }
                auth.makeAccountSection()
            }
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
        case let .transaction(id):
            session.transactions.makeDetail(id: id) { row in
                if flags.isOn(.categorySuggestions) {
                    session.insights.makeSuggestion(
                        transactionID: row.id, merchant: row.merchant, category: row.category,
                        accept: { try await session.transactions.setCategory($0, for: row.id) }
                    )
                }
            }
        case .ask: session.insights.makeAskScreen()
        case .privacy: session.privacy.makeScreen { auth.makeDeleteAccount() }
        }
    }
}
