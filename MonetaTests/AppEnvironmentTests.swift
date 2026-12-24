@testable import Auth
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

    /// Logging out on the lock screen happens before the person's session is built.
    @Test func exportFilesAreGoneAfterALogOutWithNoSession() throws {
        let environment = AppEnvironment.make(arguments: ["-uiTesting"])
        let folder = URL.temporaryDirectory.appending(path: "MonetaExport")
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        environment.removeSavedData()
        #expect(!FileManager.default.fileExists(atPath: folder.path))
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        _ = AppEnvironment.make(arguments: ["-uiTesting"])
        #expect(!FileManager.default.fileExists(atPath: folder.path))
    }

    /// After an expired session the old sync engine may still have a retry waiting.
    @Test func whenSomeoneElseSignsInTheOldSyncIsClosed() async throws {
        let environment = AppEnvironment.make(arguments: ["-uiTesting"])
        let old = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)")).sync
        let new = environment.session(for: SessionUser(id: "b-\(UUID().uuidString)")).sync
        #expect(old !== new)
        await #expect(throws: CancellationError.self) { try await old.add([]) }
        try await new.add([])
    }

    @Test func readsTheServerAddressFromTheInfoPlist() {
        let info: [String: Any] = ["MonetaAPIBaseURL": "http://localhost:3000"]
        #expect(AppEnvironment.apiBaseURL(from: info, allowsPlainHTTP: true)?.absoluteString == "http://localhost:3000")
    }

    @Test func aMissingServerAddressIsNil() {
        #expect(AppEnvironment.apiBaseURL(from: [:], allowsPlainHTTP: true) == nil)
        #expect(AppEnvironment.apiBaseURL(from: ["MonetaAPIBaseURL": 42], allowsPlainHTTP: true) == nil)
    }

    @Test func theBundledInfoPlistHasAServerAddress() {
        #expect(AppEnvironment.apiBaseURL(from: Bundle.main.infoDictionary ?? [:], allowsPlainHTTP: true) != nil)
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

    @Test(arguments: [
        (address: "https://api.example.com", allowsPlainHTTP: false, accepted: true),
        (address: "http://localhost:3000", allowsPlainHTTP: false, accepted: false),
        (address: "localhost:3000", allowsPlainHTTP: false, accepted: false),
        (address: "http://localhost:3000", allowsPlainHTTP: true, accepted: true)
    ])
    func aReleaseBuildTakesOnlyHTTPS(address: String, allowsPlainHTTP: Bool, accepted: Bool) {
        let url = AppEnvironment.apiBaseURL(from: ["MonetaAPIBaseURL": address], allowsPlainHTTP: allowsPlainHTTP)
        #expect((url != nil) == accepted)
    }
}
