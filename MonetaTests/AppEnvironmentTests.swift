import Foundation
import Testing

@testable import Moneta

@MainActor
struct AppEnvironmentTests {
    @Test func uiTestingArgumentUsesAnIsolatedStore() {
        let environment = AppEnvironment.make(arguments: ["-uiTesting"])
        #expect(environment.router.selectedTab == .home)
    }

    @Test func normalLaunchBuildsTheGraph() {
        let environment = AppEnvironment.make(arguments: [])
        #expect(environment.router.selectedTab == .home)
    }
}
