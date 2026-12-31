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
import Transfers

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
    private let signer: any TransferSigner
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
        signer: any TransferSigner = PhoneTransferSigner(),
        removeAlerts: @escaping () -> Void = BudgetsModule.removeAllAlerts
    ) {
        self.removeAlerts = removeAlerts
        self.telemetry = telemetry
        self.glance = glance
        self.flags = flags
        self.defaults = defaults
        self.signer = signer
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
            defaults: defaults, about: details, signer: signer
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

    /// Their notifications, the screen they were on, and the key that approves their transfers.
    private func forgetPerson() {
        removeAlerts()
        do {
            try signer.deleteKey()
        } catch {
            // It is worth nothing to the next person: the bank takes it for them only with their own password.
            AppLogger.make(category: "app").error("The signing key of the last person could not be removed")
        }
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
}
