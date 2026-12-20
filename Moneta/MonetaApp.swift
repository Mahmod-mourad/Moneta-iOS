import SwiftUI

@main
struct MonetaApp: App {
    @State private var environment = AppEnvironment.make()

    var body: some Scene {
        WindowGroup {
            RootTabView(router: environment.router, settings: environment.settings)
        }
    }
}
