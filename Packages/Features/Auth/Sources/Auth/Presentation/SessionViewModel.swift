import Core
import Observation

/// Where the person stands: checking, signed out or signed in. It holds no rules: the use cases
/// find out, and ``SessionState`` decides what a change means.
@MainActor
@Observable
final class SessionViewModel {
    private(set) var state: SessionState = .restoring
    /// Set when the launch check could not finish, for example offline. The saved session is kept.
    private(set) var restoreFailure: AppError?
    /// Set when pull to refresh failed. What is on screen is then the older profile.
    private(set) var refreshFailure: AppError?

    /// Called when the server ended the session, before anyone else can sign in.
    var onExpired: (() -> Void)?
    /// Called when the launch check finds nobody signed in.
    var onNoSession: (() -> Void)?
    /// Called after either of them: there is no session, and the person did not end it just now.
    var onGone: (() -> Void)?
    /// Called when the server knows the person, at sign-in and at a launch that waited for it.
    var onPresent: (() -> Void)?

    /// The person was let in with the saved profile, and the server has not been asked yet.
    private var isUnconfirmed = false
    private let restoreSession: RestoreSessionUseCase
    private let observeExpiry: ObserveSessionExpiryUseCase
    private let loadProfile: LoadProfileUseCase

    init(
        restore: RestoreSessionUseCase,
        observeExpiry: ObserveSessionExpiryUseCase,
        loadProfile: LoadProfileUseCase
    ) {
        restoreSession = restore
        self.observeExpiry = observeExpiry
        self.loadProfile = loadProfile
    }

    /// Checks the saved session, then keeps watching for the server ending it. It runs until its
    /// task is cancelled.
    func run() async {
        // Listen first, so an expiry that happens during the check is not missed.
        let expirations = observeExpiry.execute()
        await check()
        // Next to the loop, so that a slow answer does not hold back the news that the session ended.
        async let confirmed: Void = confirm()
        for await _ in expirations {
            expired()
        }
        await confirmed
    }

    /// Checks again, after a check that could not finish.
    func restore() async {
        await check()
        await confirm()
    }

    /// The server does not know the session any more.
    func expired() {
        state = state.applying(.expired)
        refreshFailure = nil
        onExpired?()
        onGone?()
    }

    private func check() async {
        restoreFailure = nil
        do {
            switch try await restoreSession.execute() {
            case let .resolved(change):
                state = state.applying(change)
                if case .signedOut = state {
                    onNoSession?()
                    onGone?()
                }
                if state.isSignedIn { onPresent?() }
            case let .opened(profile):
                state = state.applying(.restored(profile))
                isUnconfirmed = state.isSignedIn
            case let .failed(error): restoreFailure = error
            }
        } catch {
            // Cancelled: the screen went away, so there is nothing to show.
            return
        }
    }

    /// Asks the server about the person who was let in. Only the end of the session matters here: after any other failure
    /// each screen says itself that its data is older.
    private func confirm() async {
        guard isUnconfirmed else { return }
        isUnconfirmed = false
        switch await profileNow() {
        case let .success(profile): state = state.applying(.signedIn(profile))
        case .failure(.sessionExpired): expired()
        case .failure, nil: break
        }
    }

    func signedIn(_ profile: UserProfile) {
        state = state.applying(.signedIn(profile))
        onPresent?()
    }

    /// The person chose to log out. The session is already gone from this device.
    func loggedOut() {
        state = state.applying(.loggedOut)
        refreshFailure = nil
    }

    /// Loads the profile again. A failure keeps what is on screen and is remembered, so the screen
    /// can say it is old. A session the server ended sends the person to sign-in.
    func refreshProfile() async {
        guard let answer = await profileNow() else { return }
        refreshFailure = nil
        switch answer {
        case let .success(profile): state = state.applying(.signedIn(profile))
        case .failure(.sessionExpired): expired()
        case let .failure(error): refreshFailure = error
        }
    }

    /// The server's answer about the person on screen. Nil when it was cancelled, or when it comes after a log out: then
    /// it is about nobody, or about the person before.
    private func profileNow() async -> Result<UserProfile, AppError>? {
        let person = state.profile?.id
        guard let answer = try? await loadProfile.execute(), let person, state.profile?.id == person else { return nil }
        return answer
    }
}
