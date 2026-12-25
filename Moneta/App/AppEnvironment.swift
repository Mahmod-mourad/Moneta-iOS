import Accounts
import Auth
import Budgets
import Core
import Foundation
import Glance
import Observability
import Privacy
import Reports
import Settings
import Transactions

/// The composition root: the one place that builds the app's objects and hands them
/// down. Plain constructor injection, no framework (see ADR 002).
@MainActor
final class AppEnvironment {
    let router: AppRouter
    let settings: SettingsModule
    let auth: AuthModule
    let flags: FeatureFlags
    let telemetry: Telemetry
    let glance: GlanceModule
    private let storage: UserStorage
    private let connectivity: any ConnectivityMonitoring
    private let defaults: UserDefaults
    let removeAlerts: () -> Void
    /// The server ended the session. It is kept for the case that the same person comes back, and does nothing meanwhile.
    private(set) var isSessionClosed = false
    private var lastUser: SessionUser?
    /// Built for the signed-in person, and dropped when they log out.
    private(set) var session: UserSession?

    init(
        router: AppRouter, settings: SettingsModule, auth: AuthModule, storage: UserStorage,
        telemetry: Telemetry, glance: GlanceModule = GlanceModule(folder: nil), flags: FeatureFlags = FeatureFlags(),
        connectivity: any ConnectivityMonitoring = NetworkPathConnectivity(), defaults: UserDefaults = .standard,
        removeAlerts: @escaping () -> Void = BudgetsModule.removeAllAlerts
    ) {
        self.removeAlerts = removeAlerts
        self.telemetry = telemetry
        self.glance = glance
        self.flags = flags
        self.defaults = defaults
        self.connectivity = connectivity
        self.router = router
        self.settings = settings
        self.auth = auth
        self.storage = storage
        // Left behind if the app was stopped while an export was open.
        PrivacyModule.removeExportFiles()
        ReportsModule.removeExportFiles()
        SavedDataRemoval.finishInterrupted(storage: storage, defaults: defaults)
        auth.onLogout { [weak self] in self?.removeSavedData() }
        // The next person's token is in place before their session is built, so this cannot wait until then.
        auth.onSessionExpired { [weak self] in self?.closeSession() }
        watchGlance()
    }

    /// The features that hold `user`'s data. Anyone else's saved data is removed first.
    func session(for user: SessionUser) -> UserSession {
        defer { (isSessionClosed, lastUser) = (false, user) }
        if let session, session.user == user {
            session.sync.reopen()
            session.budgets.reopen()
            session.transfers.reopen()
            return session
        }
        // The server ended the last session, so there was no log out. Its unfinished work must not be counted, or
        // sent as if it were the new person's.
        session?.counts.close()
        if session != nil { closeSession() }
        // Something may have been opened for the last person after they left, such as a note from a shortcut.
        if let lastUser, lastUser != user { forgetPerson() }
        do {
            // Also when that person's session was never built, because the app was started after it ended.
            // After a log out that was not finished, their own data goes too.
            let kept = SavedDataRemoval.isPending(defaults: defaults) ? nil : user.id
            if try storage.removeAll(except: kept) { forgetPerson() }
            SavedDataRemoval.isDone(defaults: defaults)
        } catch {
            forgetPerson()
            AppLogger.make(category: "app").error("Another person's saved data could not be removed")
        }
        // Without a folder the data is kept in memory, and the app still works.
        let folder = try? storage.directory(for: user.id)
        let details = PersonDetails(
            profile: { [auth] in auth.profile }, language: { [settings] in settings.languageCode },
            locale: { [settings] in settings.locale }
        )
        let session = UserSession(
            user: user, folder: folder, client: auth.apiClient, connectivity: connectivity,
            defaults: defaults, about: details, deviceOwner: auth.makeDeviceOwnerCheck()
        )
        self.session = session
        session.counts.count(.sessionOpened)
        return session
    }

    /// The server ended the session. The person may come back, so what is saved stays.
    private func closeSession() {
        isSessionClosed = true
        session?.sync.close()
        session?.budgets.close()
        session?.transfers.close()
        removeAlerts()
        glance.remove()
    }

    /// Their notifications and the screen they were on.
    private func forgetPerson() {
        removeAlerts()
        glance.remove()
        router.reset()
    }

    /// Stops early when the system takes the time back: that cancels the task, and with it the run.
    /// False when nobody is signed in.
    func syncInBackground() async -> Bool {
        guard let session, !isSessionClosed else { return false }
        await session.sync.sync()
        await session.budgets.checkAlerts()
        await publishGlance()
        await session.scheduleBackgroundSync()
        return true
    }

    /// A chosen log out leaves nothing behind. An expired session keeps the cache.
    func removeSavedData() {
        let leaving = session
        session = nil
        // At once and without the session: on the lock screen there is none yet.
        forgetPerson()
        leaving?.sync.close()
        leaving?.budgets.close()
        leaving?.transfers.close()
        leaving?.counts.close()
        PrivacyModule.removeExportFiles()
        ReportsModule.removeExportFiles()
        let removal = SavedDataRemoval(storage: storage, defaults: defaults) { [weak self] in self?.session?.user.id }
        removal.start()
        Task {
            do {
                try await removal.run { await leaving?.erase() }
            } catch {
                AppLogger.make(category: "app").error("Saved data could not be removed at log out")
            }
        }
    }

    /// The real environment. UI tests pass `-uiTesting` and get an isolated store, so
    /// they never read or change the language the person saved on the device.
    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        let defaults = defaults(for: arguments)
        return AppEnvironment(
            router: AppRouter(),
            settings: SettingsModule(defaults: defaults),
            auth: AuthModule(configuration: authConfiguration(for: arguments)),
            storage: storage(for: arguments),
            telemetry: Telemetry(folder: diagnosticsFolder(for: arguments)),
            glance: GlanceModule(folder: glanceFolder(for: arguments), defaults: defaults),
            flags: flags(for: arguments),
            connectivity: connectivity(for: arguments),
            defaults: defaults
        )
    }

    private static func connectivity(for arguments: [String]) -> any ConnectivityMonitoring {
        #if DEBUG
            if let stand = StandInConnectivity(arguments: arguments) { return stand }
        #endif
        return NetworkPathConnectivity()
    }

    /// Release builds ignore the flag.
    static func isUITesting(_ arguments: [String]) -> Bool {
        #if DEBUG
            return arguments.contains("-uiTesting")
        #else
            return false
        #endif
    }

    static func diagnosticsFolder(for arguments: [String]) -> URL {
        guard isUITesting(arguments) else { return .applicationSupportDirectory.appending(path: "Moneta/Diagnostics") }
        return .temporaryDirectory.appending(path: "uitesting-diagnostics-\(UUID().uuidString)")
    }

    /// `FeatureFlags.json` in the app. A debug build can also turn one off with `-flagOff <name>`.
    static func flags(for arguments: [String], bundle: Bundle = .main) -> FeatureFlags {
        let json = bundle.url(forResource: "FeatureFlags", withExtension: "json").flatMap { try? Data(contentsOf: $0) }
        #if DEBUG
            return FeatureFlags(json: json, arguments: arguments)
        #else
            return FeatureFlags(json: json)
        #endif
    }

    /// `-uiTesting` gets a fresh temporary folder.
    static func storage(for arguments: [String]) -> UserStorage {
        guard isUITesting(arguments) else { return UserStorage() }
        return UserStorage(root: URL.temporaryDirectory.appending(path: "uitesting-\(UUID().uuidString)"))
    }

    /// `-uiTesting` in a debug build gets a stand-in server and an in-memory Keychain, so UI tests
    /// do not need the mock API and never touch the real session. Release builds ignore the flag.
    static func authConfiguration(
        for arguments: [String],
        info: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> AuthConfiguration {
        #if DEBUG
            if arguments.contains("-uiTesting") {
                return .uiTesting(
                    uiTestingScenario(from: arguments),
                    rest: StandInBank(),
                    lockTimeout: lockTimeout(from: arguments)
                )
            }
        #endif
        #if DEBUG
            let allowsPlainHTTP = true
        #else
            let allowsPlainHTTP = false
        #endif
        guard let baseURL = apiBaseURL(from: info, allowsPlainHTTP: allowsPlainHTTP) else {
            preconditionFailure("MonetaAPIBaseURL in Info.plist is missing, or is not HTTPS in a release build")
        }
        return AuthConfiguration(baseURL: baseURL, keychain: SystemKeychain(service: "com.moneta.app.session"))
    }

    #if DEBUG
        /// `-appLockSeconds N` shortens the background time before the app locks, so a UI test does not
        /// wait 30 seconds. Only the `-uiTesting` configuration above reads it, and that exists in
        /// debug builds only.
        static func lockTimeout(from arguments: [String]) -> Duration? {
            guard let flag = arguments.firstIndex(of: "-appLockSeconds"), arguments.indices.contains(flag + 1),
                  let seconds = Int(arguments[flag + 1]), seconds > 0 else { return nil }
            return .seconds(seconds)
        }

        /// The name after `-uiTestingScenario`. Anything missing or unknown is the normal server.
        static func uiTestingScenario(from arguments: [String]) -> UITestingScenario {
            guard let flag = arguments.firstIndex(of: "-uiTestingScenario"),
                  arguments.indices.contains(flag + 1) else { return .standard }
            return UITestingScenario(rawValue: arguments[flag + 1]) ?? .standard
        }
    #endif

    /// Passwords and tokens go to this address, so only a debug build, which talks to the mock
    /// API on this Mac, may use one without HTTPS.
    static func apiBaseURL(from info: [String: Any], allowsPlainHTTP: Bool) -> URL? {
        guard let url = (info["MonetaAPIBaseURL"] as? String).flatMap({ URL(string: $0) }),
              allowsPlainHTTP || url.scheme == "https" else { return nil }
        return url
    }

    /// `-uiTesting` gets a fresh private suite; anything else gets the real store.
    static func defaults(for arguments: [String]) -> UserDefaults {
        guard isUITesting(arguments) else { return .standard }
        let name = "moneta.uitesting"
        // `init(suiteName:)` only returns nil for the app's own bundle id or the global
        // domain, neither of which this name is. The fallback is not expected to run.
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
