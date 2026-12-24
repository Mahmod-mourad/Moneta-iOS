import SwiftUI

@main
struct MonetaApp: App {
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            // The language applies to the sign-in screen too, so it is set outside the gate.
            environment.auth.makeGate { user in
                RootTabView(router: environment.router, settings: environment.settings, auth: environment.auth,
                    session: environment.session(for: user), flags: environment.flags,
                    telemetry: environment.telemetry)
            }
            .task { environment.telemetry.start() }
            .environment(\.locale, environment.settings.locale)
            .environment(\.layoutDirection, environment.settings.layoutDirection)
        }
        // Only for the person whose session is still in memory. When the system started the app again for this,
        // nobody is signed in yet, and it ends at once.
        .backgroundTask(.appRefresh(BackgroundSync.taskID)) { await environment.syncInBackground() }
    }
}
