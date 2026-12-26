@testable import Auth
import Core
import Foundation
@testable import Moneta
import Settings
import Testing
@testable import Transfers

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

    private func environment(
        root: URL, defaults: UserDefaults = .standard, removals: @escaping () -> Void
    ) -> AppEnvironment {
        AppEnvironment(
            router: AppRouter(), settings: SettingsModule(defaults: AppEnvironment.defaults(for: ["-uiTesting"])),
            auth: AuthModule(configuration: AppEnvironment.authConfiguration(for: ["-uiTesting"])),
            storage: UserStorage(root: root),
            telemetry: Telemetry(folder: AppEnvironment.diagnosticsFolder(for: ["-uiTesting"])),
            defaults: defaults, removeAlerts: removals
        )
    }

    /// On the lock screen, before the person's features exist.
    @Test func alertsAreGoneAfterALogOutWithNoSession() {
        var removals = 0
        let environment = environment(root: .temporaryDirectory.appending(path: UUID().uuidString)) { removals += 1 }
        environment.removeSavedData()
        #expect(removals == 1)
    }

    /// The app was started after the first person's session had ended, so their features were never built.
    @Test func theNextPersonGetsNeitherTheAlertsNorTheScreenOfTheLast() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        _ = try UserStorage(root: root).directory(for: "first")
        var removals = 0
        let environment = environment(root: root) { removals += 1 }
        environment.router.selectedTab = .settings
        _ = environment.session(for: SessionUser(id: "second"))
        #expect(removals == 1)
        #expect(environment.router.selectedTab == .home)
    }

    /// One person logs out, the next signs in while that is still going on, and the app is stopped.
    @Test func anInterruptedLogOutDoesNotDeleteTheNextPersonsData() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let storage = UserStorage(root: root)
        _ = try storage.directory(for: "first")
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let environment = environment(root: root, defaults: defaults) {}
        SavedDataRemoval(storage: storage, defaults: defaults) { nil }.start()
        _ = environment.session(for: SessionUser(id: "second"))
        let second = try storage.directory(for: "second")
        SavedDataRemoval.finishInterrupted(storage: storage, defaults: defaults)
        #expect(FileManager.default.fileExists(atPath: second.path))
    }

    /// The removal failed at the start of the app, and now the same person signs in. It was promised to them.
    @Test func aLogOutThatWasNotFinishedIsFinishedForTheSamePersonToo() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        let storage = UserStorage(root: root)
        let old = try storage.directory(for: "first").appending(path: "old")
        try Data().write(to: old)
        let defaults = try #require(UserDefaults(suiteName: UUID().uuidString))
        let environment = environment(root: root, defaults: defaults) {}
        SavedDataRemoval(storage: storage, defaults: defaults) { nil }.start()
        _ = environment.session(for: SessionUser(id: "first"))
        #expect(!FileManager.default.fileExists(atPath: old.path))
    }

    @Test func thePersonWhoComesBackKeepsTheirAlerts() throws {
        let root = URL.temporaryDirectory.appending(path: UUID().uuidString)
        _ = try UserStorage(root: root).directory(for: "first")
        var removals = 0
        let environment = environment(root: root) { removals += 1 }
        _ = environment.session(for: SessionUser(id: "first"))
        _ = environment.session(for: SessionUser(id: "first"))
        #expect(removals == 0)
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

    /// A transfer whose answer was lost must not go on in the next session.
    @Test func transfersStopWithTheSessionAndGoOnForTheSamePerson() {
        let environment = AppEnvironment.make(arguments: ["-uiTesting"])
        let person = SessionUser(id: "a-\(UUID().uuidString)")
        let transfers = environment.session(for: person).transfers
        environment.auth.session.onExpired?()
        #expect(transfers.door.isClosed)
        _ = environment.session(for: person)
        #expect(!transfers.door.isClosed)
        environment.removeSavedData()
        #expect(transfers.door.isClosed)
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
        (arguments: ["-uiTestingScenario", "offlineAtLaunch"], scenario: .offlineAtLaunch),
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
