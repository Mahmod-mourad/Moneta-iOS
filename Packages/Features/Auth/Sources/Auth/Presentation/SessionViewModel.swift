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
    /// Called when the server knows the person, at sign-in and at launch.
    var onPresent: (() -> Void)?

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
        await restore()
        for await _ in expirations {
            expired()
        }
    }

    /// The server does not know the session any more.
    func expired() {
        state = state.applying(.expired)
        refreshFailure = nil
        onExpired?()
        onGone?()
    }

    func restore() async {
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
            case let .failed(error): restoreFailure = error
            }
        } catch {
            // Cancelled: the screen went away, so there is nothing to show.
            return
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
        let person = state.profile?.id
        // An answer that comes after a log out is about nobody, or about the person before.
        guard let result = try? await loadProfile.execute(), let person, state.profile?.id == person else { return }
        refreshFailure = nil
        switch result {
        case let .success(profile): state = state.applying(.signedIn(profile))
        case .failure(.sessionExpired): expired()
        case let .failure(error): refreshFailure = error
        }
    }
}
