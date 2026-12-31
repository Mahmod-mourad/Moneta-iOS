import Budgets
import DesignSystem
import Glance
import SwiftUI
import Transfers

@main
struct MonetaApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var delegate
    private var environment: AppEnvironment { delegate.environment }

    var body: some Scene {
        WindowGroup {
            // The language applies to the sign-in screen too, so it is set outside the gate.
            environment.auth.makeGate { user in
                RootTabView(router: environment.router, settings: environment.settings, auth: environment.auth,
                    session: environment.session(for: user), flags: environment.flags,
                    telemetry: environment.telemetry, glance: environment.glance,
                    publish: { await environment.publishGlance() })
            }
            .task { environment.telemetry.start() }
            // Opens behind the sign-in or the lock, and is there after it.
            .onOpenURL { url in
                if let link = BudgetLink(url) { environment.router.receive(.budget(link)) }
                if let link = TransferLink(url) { environment.router.receive(.transfer(link)) }
                if GlanceLink(url) == .home { environment.router.receive(.home) }
            }
            .environment(\.locale, environment.settings.locale)
            .environment(\.layoutDirection, environment.settings.layoutDirection)
            // For menus, tabs and buttons of the system. Its own blue is under 4.5:1 on white.
            .tint(DSColor.accent)
        }
        // Only for the person whose session is still in memory. When the system started the app again for this,
        // nobody is signed in yet, and it ends at once.
        .backgroundTask(.appRefresh(BackgroundSync.taskID)) { _ = await environment.syncInBackground() }
    }
}
