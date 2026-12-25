@testable import Auth
import Core
import Foundation
@testable import Moneta
import Settings
import Testing

/// From the button to the files: a person logs out or deletes the account, and nothing of theirs is left.
@MainActor
struct LeavingTests {
    private let root = URL.temporaryDirectory.appending(path: "leaving-\(UUID().uuidString)")
    private let defaults: UserDefaults

    init() throws { defaults = try #require(UserDefaults(suiteName: "leaving-\(UUID().uuidString)")) }

    private var folders: [String] { (try? FileManager.default.contentsOfDirectory(atPath: root.path)) ?? [] }

    private func signedIn() async throws -> AppEnvironment {
        let arguments = ["-uiTesting"]
        let environment = AppEnvironment(
            router: AppRouter(), settings: SettingsModule(defaults: AppEnvironment.defaults(for: arguments)),
            auth: AuthModule(configuration: AppEnvironment.authConfiguration(for: arguments)),
            storage: UserStorage(root: root),
            telemetry: Telemetry(folder: AppEnvironment.diagnosticsFolder(for: arguments)),
            defaults: defaults, removeAlerts: {}
        )
        environment.auth.login.email = "demo@moneta.test"
        environment.auth.login.password = "moneta-demo-pass"
        await environment.auth.login.submit()
        let profile = try #require(environment.auth.session.state.profile)
        let session = environment.session(for: SessionUser(id: profile.id))
        _ = try await session.accounts.list()
        try #require(folders.count == 1)
        return environment
    }

    private func isEmptyInTheEnd() async throws -> Bool {
        for _ in 0..<500 {
            if folders.isEmpty, !SavedDataRemoval.isPending(defaults: defaults) { return true }
            try await Task.sleep(for: .milliseconds(10))
        }
        return false
    }

    @Test func aLogOutRemovesEverything() async throws {
        let environment = try await signedIn()
        await environment.auth.account.logOut()
        #expect(environment.session == nil)
        #expect(try await isEmptyInTheEnd())
    }

    @Test func deletingTheAccountRemovesEverything() async throws {
        let environment = try await signedIn()
        environment.auth.deletion.password = "moneta-demo-pass"
        await environment.auth.deletion.submit()
        #expect(environment.auth.session.state == .signedOut(.loggedOut))
        #expect(environment.session == nil)
        #expect(try await isEmptyInTheEnd())
    }

    /// The person may come back, so the saved data stays.
    @Test func aSessionThatEndedKeepsTheData() async throws {
        let environment = try await signedIn()
        environment.auth.session.expired()
        #expect(environment.isSessionClosed)
        try await Task.sleep(for: .milliseconds(50))
        #expect(folders.count == 1)
    }
}
