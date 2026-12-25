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

    private func environment(
        defaults: UserDefaults? = nil, configuration: AuthConfiguration? = nil
    ) -> AppEnvironment {
        let arguments = ["-uiTesting", "-standInReports", "-standInBudgets"]
        let defaults = defaults ?? AppEnvironment.defaults(for: arguments)
        return AppEnvironment(
            router: AppRouter(), settings: SettingsModule(defaults: defaults),
            auth: AuthModule(configuration: configuration ?? AppEnvironment.authConfiguration(for: arguments)),
            storage: AppEnvironment.storage(for: arguments),
            telemetry: Telemetry(folder: AppEnvironment.diagnosticsFolder(for: arguments)),
            glance: GlanceModule(folder: folder, defaults: defaults, reload: {}), removeAlerts: {}
        )
    }

    /// Without a token the bank answers nothing, and there would be no numbers to publish.
    private func signIn(to environment: AppEnvironment) async {
        environment.auth.login.email = "demo@moneta.test"
        environment.auth.login.password = "moneta-demo-pass"
        await environment.auth.login.submit()
    }

    private func lockedConfiguration() throws -> AuthConfiguration {
        let configuration = AppEnvironment.authConfiguration(for: ["-uiTesting"])
        try KeychainAppLockRepository(keychain: configuration.keychain).setEnabled(true)
        return configuration
    }

    /// What the app lock protects must not stay on the Home Screen until the next numbers.
    @Test func turningTheAppLockOnTakesTheNumbersOutAtOnce() async throws {
        let environment = environment()
        try GlanceStore(folder: folder).write(shown)
        environment.auth.account.load()
        await environment.auth.account.setLock(enabled: true, reason: "")
        try #require(environment.auth.isAppLockOn)
        #expect(saved?.content == .hidden)
    }

    /// The app may have been stopped right after the lock was turned on.
    @Test func aStartWithTheAppLockOnHidesTheNumbers() throws {
        try GlanceStore(folder: folder).write(shown)
        _ = try environment(configuration: lockedConfiguration())
        #expect(saved?.content == .hidden)
    }

    @Test func withTheAppLockOnNoNumberIsPublished() async throws {
        let environment = try environment(configuration: lockedConfiguration())
        await signIn(to: environment)
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        await environment.publishGlance()
        #expect(saved?.content == .hidden)
    }

    /// The numbers of one person were asked for, and then somebody else signed in.
    @Test func theNumbersOfTheLastPersonAreNotPublishedForTheNext() async {
        let environment = environment()
        await signIn(to: environment)
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        let publishing = Task { await environment.publishGlance() }
        let next = Task { _ = environment.session(for: SessionUser(id: "b-\(UUID().uuidString)")) }
        await next.value
        await publishing.value
        #expect(saved == nil)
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

    /// The person may come back, so the session is kept. It must not publish in the meantime.
    @Test func afterTheServerEndedTheSessionNothingIsPublished() async throws {
        let environment = environment()
        await signIn(to: environment)
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        try GlanceStore(folder: folder).write(shown)
        environment.auth.session.onExpired?()
        #expect(saved == nil, "The numbers of the last session are still there")
        #expect(await environment.syncInBackground() == false)
        await environment.publishGlance()
        #expect(saved == nil)
    }

    /// In the moment between the request to publish and its start. Somebody is signed in, or there would be no numbers
    /// anyway: the second case shows that there are some.
    @Test(arguments: [true, false]) func aSessionThatEndsBeforeItStartsPublishesNothing(ends: Bool) async {
        let environment = environment()
        await signIn(to: environment)
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        let publishing = Task { await environment.publishGlance() }
        let ending = Task { if ends { environment.auth.session.onExpired?() } }
        await ending.value
        await publishing.value
        #expect((saved == nil) == ends)
    }

    private var shown: Glance {
        let month = DateInterval(start: Date(), duration: 60)
        return Glance(savedAt: Date(), language: "en", content: .shown(
            GlanceNumbers(total: Money(amount: 5, currency: .eur), monthSpending: nil, budgets: nil, month: month)
        ))
    }

    /// Before anything is worked out again. The next answer may take a minute.
    @Test func hidingTakesTheNumbersOutBeforeItReturns() throws {
        let environment = environment()
        try GlanceStore(folder: folder).write(shown)
        environment.glance.hidesBalances = true
        #expect(saved?.content == .hidden)
    }

    @Test func aStartWithoutASessionRemovesWhatWasLeft() throws {
        let environment = environment()
        try GlanceStore(folder: folder).write(Glance(savedAt: Date(), language: "en", content: .hidden))
        environment.auth.session.onNoSession?()
        #expect(saved == nil)
    }

    @Test func aStartHidesNumbersThatShouldNotBeThere() throws {
        let numbers = GlanceNumbers(
            total: nil, monthSpending: nil, budgets: nil, month: DateInterval(start: Date(), duration: 60)
        )
        try GlanceStore(folder: folder).write(Glance(savedAt: Date(), language: "en", content: .shown(numbers)))
        let arguments = ["-uiTesting"]
        let defaults = AppEnvironment.defaults(for: arguments)
        GlanceModule(folder: nil, defaults: defaults, reload: {}).hidesBalances = true
        let environment = environment(defaults: defaults)
        #expect(environment.glance.hidesBalances)
        #expect(saved?.content == .hidden)
    }

    @Test func aRequestWaitsForAnOpenSheet() async {
        let router = AppRouter()
        router.receive(.note("Lunch"))
        var asked = 0
        await router.applyPending {
            asked += 1
            #expect(router.selectedTab == .home)
            return asked < 3
        }
        #expect(asked == 3)
        #expect(router.selectedTab == .transactions)
        #expect(router.pending == nil)
    }

    @Test func aRequestIsNotForTheNextPerson() async {
        let environment = environment()
        _ = environment.session(for: SessionUser(id: "a-\(UUID().uuidString)"))
        environment.auth.session.onExpired?()
        environment.router.receive(.note("Lunch"))
        _ = environment.session(for: SessionUser(id: "b-\(UUID().uuidString)"))
        #expect(environment.router.pending == nil)
    }

    @Test func aShortcutOpensTheEditorAndSavesNothing() async {
        let router = AppRouter()
        router.push(.transaction("old"), on: .transactions)
        router.receive(.note("Lunch"))
        let id = router.pending?.id ?? UUID()
        await router.applyPending { false }
        #expect(router.selectedTab == .transactions)
        #expect(router.path(for: .transactions).wrappedValue == [.noteOnNewest("Lunch", id: id)])
    }

    @Test func uiTestsWriteToTheSharedFolderOnlyWhenTheyAsk() {
        #expect(AppEnvironment.glanceFolder(for: ["-uiTesting"]) != GlanceModule.sharedFolder)
        #expect(AppEnvironment.glanceFolder(for: ["-uiTesting", "-sharedGlance"]) == GlanceModule.sharedFolder)
        #expect(GlanceModule.sharedFolder != nil, "The app group is missing in the entitlements")
    }
}
