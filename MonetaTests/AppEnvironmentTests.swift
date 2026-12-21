import Auth
import Foundation
@testable import Moneta
import Testing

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

    @Test func readsTheServerAddressFromTheInfoPlist() {
        let info: [String: Any] = ["MonetaAPIBaseURL": "http://localhost:3000"]
        #expect(AppEnvironment.apiBaseURL(from: info)?.absoluteString == "http://localhost:3000")
    }

    @Test func aMissingServerAddressIsNil() {
        #expect(AppEnvironment.apiBaseURL(from: [:]) == nil)
        #expect(AppEnvironment.apiBaseURL(from: ["MonetaAPIBaseURL": 42]) == nil)
    }

    @Test func theBundledInfoPlistHasAServerAddress() {
        #expect(AppEnvironment.apiBaseURL(from: Bundle.main.infoDictionary ?? [:]) != nil)
    }

    @Test(arguments: [
        (arguments: ["-uiTesting"], scenario: UITestingScenario.standard),
        (arguments: ["-uiTestingScenario", "serverDownAtLaunch"], scenario: .serverDownAtLaunch),
        (arguments: ["-uiTestingScenario", "sessionEndsOnRefresh"], scenario: .sessionEndsOnRefresh),
        (arguments: ["-uiTestingScenario", "nonsense"], scenario: .standard),
        (arguments: ["-uiTestingScenario"], scenario: .standard)
    ])
    func readsTheUITestingScenario(arguments: [String], scenario: UITestingScenario) {
        #expect(AppEnvironment.uiTestingScenario(from: arguments) == scenario)
    }
}
