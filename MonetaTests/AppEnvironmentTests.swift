import Foundation
import Testing

@testable import Moneta

@MainActor
struct AppEnvironmentTests {
    @Test func uiTestingArgumentUsesAnIsolatedStore() {
        let key = "moneta.tests.isolation.\(UUID().uuidString)"
        let isolated = AppEnvironment.defaults(for: ["-uiTesting"])
        isolated.set("written-by-ui-test", forKey: key)
        defer { isolated.removeObject(forKey: key) }

        #expect(UserDefaults.standard.string(forKey: key) == nil)
    }

    @Test func normalLaunchUsesTheRealStore() {
        #expect(AppEnvironment.defaults(for: []) === UserDefaults.standard)
    }

    @Test func buildsTheObjectGraph() {
        let environment = AppEnvironment.make(arguments: ["-uiTesting"])
        #expect(environment.router.selectedTab == .home)
    }
}
