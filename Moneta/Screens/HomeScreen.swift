import Accounts
import Auth
import DesignSystem
import Observability
import SwiftUI

/// Home is made of the parts of six features. They do not know each other, so the app puts them together.
struct HomeScreen: View {
    let router: AppRouter
    let auth: AuthModule
    let session: UserSession
    let flags: FeatureFlags

    var body: some View {
        session.accounts.makeHome(
            header: auth.makeProfileLine(),
            action: session.transfers.makeEntry { router.showRoot(of: .transfer) },
            footer: VStack(alignment: .leading, spacing: DSSpacing.md) {
                month
                session.transactions.makeLatest(
                    onSelect: { id in
                        router.showRoot(of: .transactions)
                        router.push(.transaction(id), on: .transactions)
                    },
                    onAll: {
                        session.transactions.showAll()
                        router.showRoot(of: .transactions)
                    }
                )
            },
            actions: AccountsHomeActions(
                onSelect: { id in
                    session.transactions.show(accountID: id)
                    router.showRoot(of: .transactions)
                },
                onRefresh: {
                    async let profile: Void = auth.refreshProfile()
                    async let rows: Void = session.transactions.reload()
                    _ = await (profile, rows)
                    await session.refreshFigures()
                }
            )
        )
        // The total is the headline here, so the name of the screen does not need to be one.
        .toolbarTitleDisplayMode(.inline)
        .task { await session.refreshFigures() }
    }

    private var month: some View {
        VStack(alignment: .leading, spacing: DSSpacing.sm) {
            AdaptiveHeader(title: Text("home.month"))
            DSCard(ofRows: true) {
                VStack(spacing: 0) {
                    session.reports.makeEntry(spent: session.figures.spent) { router.push(.reports, on: .home) }
                    Divider()
                    session.budgets.makeEntry(fullest: session.figures.fullest) { router.push(.budgets, on: .home) }
                    if flags.isOn(.askMoneta) {
                        Divider()
                        session.insights.makeEntry {
                            session.counts.count(.screen(.ask))
                            router.push(.ask, on: .home)
                        }
                    }
                }
            }
        }
    }
}
