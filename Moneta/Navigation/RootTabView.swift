import Auth
import Settings
import SwiftUI

/// The tab bar and one `NavigationStack` per tab. Also applies the chosen language to
/// the whole tree, so every screen follows the in-app language switch.
struct RootTabView: View {
    @Bindable var router: AppRouter
    let settings: SettingsModule
    let auth: AuthModule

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
        .environment(\.locale, settings.locale)
        .environment(\.layoutDirection, settings.layoutDirection)
    }

    @ViewBuilder
    private func content(for tab: AppTab) -> some View {
        switch tab {
        case .home:
            HomeScreen(
                profileCard: auth.makeProfileCard(),
                onRefresh: { await auth.refreshProfile() },
                onShow: { router.push($0, on: .home) }
            )
        case .transactions: TransactionsScreen()
        case .transfer: TransferScreen()
        case .settings: settings.makeView { auth.makeAccountSection() }
        }
    }

    @ViewBuilder
    private func destination(for route: Route) -> some View {
        switch route {
        case .loadingSample: LoadingSampleScreen()
        case .errorSample: ErrorSampleScreen()
        }
    }
}
