import Accounts
@testable import Auth
import Core
import Foundation
@testable import Glance
@testable import Moneta
import Settings
import Testing

/// What the app puts where widgets can read it.
@MainActor
struct GlanceWiringTests {
    private let folder = URL.temporaryDirectory.appending(path: "glance-\(UUID().uuidString)")
    private var saved: Glance? { GlanceStore(folder: folder).read() }

    private func environment(_ arguments: [String] = []) -> AppEnvironment {
        let arguments = ["-uiTesting", "-standInReports", "-standInBudgets"] + arguments
        let defaults = AppEnvironment.defaults(for: arguments)
        return AppEnvironment(
            router: AppRouter(), settings: SettingsModule(defaults: defaults),
            auth: AuthModule(configuration: AppEnvironment.authConfiguration(for: arguments)),
            storage: AppEnvironment.storage(for: arguments),
            telemetry: Telemetry(folder: AppEnvironment.diagnosticsFolder(for: arguments)),
            glance: GlanceModule(folder: folder, defaults: defaults, reload: {}), removeAlerts: {}
        )
    }

    @Test func withoutASessionNothingIsPublished() async {
        await environment().publishGlance()
        #expect(saved == nil)
    }

    @Test func aLogOutAndAnEndedSessionRemoveIt() async throws {
        let environment = environment()
        try GlanceStore(folder: folder).write(Glance(savedAt: Date(), language: "en", content: .hidden))
        environment.removeSavedData()
        #expect(saved == nil)
        try GlanceStore(folder: folder).write(Glance(savedAt: Date(), language: "en", content: .hidden))
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        _ = environment.session(for: SessionUser(id: "b-\(UUID().uuidString)"))
        #expect(saved == nil)
    }

    @Test func hidingBalancesIsPublishedAtOnce() async throws {
        let environment = environment()
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        environment.glance.hidesBalances = true
        for _ in 0..<200 where saved == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(saved?.content == .hidden)
    }

    @Test func aShortcutOpensTheEditorAndSavesNothing() {
        let router = AppRouter()
        router.push(.transaction("old"), on: .transactions)
        router.addNoteToNewest("Lunch")
        #expect(router.selectedTab == .transactions)
        #expect(router.path(for: .transactions).wrappedValue == [.noteOnNewest("Lunch")])
    }

    @Test func uiTestsWriteToTheSharedFolderOnlyWhenTheyAsk() {
        #expect(AppEnvironment.glanceFolder(for: ["-uiTesting"]) != GlanceModule.sharedFolder)
        #expect(AppEnvironment.glanceFolder(for: ["-uiTesting", "-sharedGlance"]) == GlanceModule.sharedFolder)
        #expect(GlanceModule.sharedFolder != nil, "The app group is missing in the entitlements")
    }
}
