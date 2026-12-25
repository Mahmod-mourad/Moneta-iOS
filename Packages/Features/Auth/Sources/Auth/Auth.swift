import Core
import Foundation
import MonetaNetworking
import SwiftUI

/// What the Auth feature needs from the app: where the server is and where secrets are kept.
public struct AuthConfiguration: Sendable {
    let baseURL: URL
    let keychain: any KeychainStoring
    let transport: any HTTPTransport
    let deviceOwner: any DeviceOwnerAuthenticating
    /// How long the app may stay in the background before it locks. Always 30 seconds outside a
    /// debug UI test build (ADR 007).
    let lockTimeout: Duration

    /// - Parameters:
    ///   - baseURL: The bank's server, for example `http://localhost:3000`.
    ///   - keychain: Where the session and the app lock setting are stored.
    public init(baseURL: URL, keychain: any KeychainStoring) {
        self.init(
            baseURL: baseURL,
            keychain: keychain,
            transport: URLSessionTransport(),
            deviceOwner: LocalAuthenticationAuthenticator()
        )
    }

    init(
        baseURL: URL,
        keychain: any KeychainStoring,
        transport: any HTTPTransport,
        deviceOwner: any DeviceOwnerAuthenticating,
        lockTimeout: Duration = AppLockPolicy.timeout
    ) {
        self.lockTimeout = lockTimeout
        self.baseURL = baseURL
        self.keychain = keychain
        self.transport = transport
        self.deviceOwner = deviceOwner
    }
}

/// Who is signed in, as much as other parts of the app need to know.
public struct SessionUser: Hashable, Sendable {
    public let id: String
}

/// What the bank knows about the person, for the export of their data.
public struct AccountProfile: Equatable, Sendable {
    public let name: String
    public let email: String
    public let memberSince: Date
}

/// The answer to "is the person holding the device its owner?", for features that move money.
public enum DeviceOwnerCheck: Equatable, Sendable {
    case passed
    /// The person closed the prompt.
    case cancelled
    /// The face, finger or passcode was wrong.
    case failed
    /// The device has no passcode, or cannot check right now. Callers must treat it as "no".
    case unavailable
}

/// The public entry point of the Auth feature: sign-in, the saved session, and the profile.
/// Everything else in the package is internal. The app never sees a token or a session state.
@MainActor
public final class AuthModule {
    let session: SessionViewModel
    let login: LoginViewModel
    let account: AccountSectionViewModel
    private let lock: AppLockViewModel
    let deletion: DeleteAccountViewModel
    private let logoutObserver = LogoutObserver()
    private let deviceOwner: any DeviceOwnerAuthenticating
    private let readLock: LoadAppLockSettingUseCase

    /// Sends requests with the signed-in session: it adds the token and refreshes it.
    public let apiClient: APIClient

    public init(configuration: AuthConfiguration) {
        var client = APIClientConfiguration(baseURL: configuration.baseURL)
        client.logSubsystem = "com.moneta.app"
        let repository = RemoteAuthRepository(
            configuration: client,
            transport: configuration.transport,
            keychain: configuration.keychain
        )
        let setting = KeychainAppLockRepository(keychain: configuration.keychain)
        let leave = LeaveUseCase(
            notes: KeychainLeaveNoteRepository(keychain: configuration.keychain), lock: setting
        )
        let session = Self.makeSession(repository, leave: leave)
        let login = LoginViewModel(login: LoginUseCase(repository: repository)) { profile in
            session.signedIn(profile)
        }
        apiClient = repository.sessionClient
        self.session = session
        self.login = login
        let owner = configuration.deviceOwner
        deviceOwner = owner
        lock = AppLockViewModel(
            evaluate: EvaluateAppLockUseCase(
                repository: setting, authenticator: owner, timeout: configuration.lockTimeout
            ),
            unlock: UnlockAppUseCase(authenticator: owner)
        )
        let delete = DeleteAccountUseCase(repository: repository, lock: setting, leave: leave)
        deletion = Self.makeDeletion(delete, session: session, login: login, observer: logoutObserver)
        logoutObserver.watch(session, leave: leave)
        readLock = LoadAppLockSettingUseCase(repository: setting, authenticator: owner)
        account = AccountSectionViewModel(
            loadSetting: readLock,
            setLock: SetAppLockUseCase(repository: setting, authenticator: owner),
            logout: LogoutUseCase(repository: repository, leave: leave)
        ) { [logoutObserver] in
            session.loggedOut()
            login.reset()
            logoutObserver.left()
        }
    }

    private static func makeSession(_ repository: any AuthRepository, leave: LeaveUseCase) -> SessionViewModel {
        SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository, leave: leave),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
    }

    private static func makeDeletion(
        _ delete: DeleteAccountUseCase, session: SessionViewModel, login: LoginViewModel, observer: LogoutObserver
    ) -> DeleteAccountViewModel {
        DeleteAccountViewModel(delete: delete) { confirmed in
            // Not confirmed means the session had ended, and the sign-in screen says that.
            if confirmed { session.loggedOut() } else { session.expired() }
            login.reset()
            observer.left()
        }
    }

    /// Called after the person chose to log out or deleted their account, so their saved data can be removed. Also
    /// when that only turns out later. An ordinary session the server ended does not call it.
    public func onLogout(_ handler: @escaping @MainActor () -> Void) {
        logoutObserver.handler = handler
    }

    /// Called when the server ended the session, so that nothing of this person is sent with the next one's session.
    public func onSessionExpired(_ handler: @escaping @MainActor () -> Void) {
        session.onExpired = handler
    }

    /// Called when the app starts and nobody is signed in, for what an app that was killed at log out left behind.
    public func onNoSession(_ handler: @escaping @MainActor () -> Void) {
        session.onNoSession = handler
    }

    /// Called at once when the person turned the app lock on or off.
    public func onLockChanged(_ handler: @escaping @MainActor () -> Void) {
        account.onLockChanged = handler
    }

    /// Wraps the app. Shows a spinner while the saved session is checked, the sign-in screen
    /// when signed out, the lock screen while the app is locked, and otherwise `content`.
    public func makeGate(@ViewBuilder content: @escaping (SessionUser) -> some View) -> some View {
        SessionGateView(session: session, login: login, lock: lock, account: account, content: content)
    }

    /// The signed-in person's name, and a message when the last refresh failed.
    public func makeProfileLine() -> some View {
        ProfileLine(session: session)
    }

    /// The signed-in person's name, email and since when. Empty until the profile is known.
    public func makeProfileCard() -> some View {
        ProfileCardHost(session: session)
    }

    /// The account part of Settings: the app lock switch and Log out. Logging out sends the
    /// person to the sign-in screen through the gate.
    public func makeAccountSection() -> some View {
        AccountSectionView(viewModel: account)
    }

    /// The part of the Privacy screen that deletes the account. It asks for the password again, and
    /// ends like a log out.
    public func makeDeleteAccount() -> some View {
        DeleteAccountView(viewModel: deletion)
    }

    /// The signed-in person's profile, for the export of their data. Nil until it is known.
    public var profile: AccountProfile? {
        session.state.profile.map {
            AccountProfile(name: $0.displayName, email: $0.email, memberSince: $0.memberSince)
        }
    }

    /// Whether the app lock is on. A setting that cannot be read counts as on, so that nothing is shown by mistake.
    public var isAppLockOn: Bool {
        guard case let .success(setting) = readLock.execute() else { return true }
        return setting.isEnabled
    }

    /// A check that the person holding the device is its owner, with the system Face ID, Touch ID
    /// or passcode prompt. `reason` is the text under the prompt, already translated. A device with
    /// no passcode answers `.unavailable`: unlike the app lock, a transfer must not go ahead.
    public func makeDeviceOwnerCheck() -> @Sendable (String) async -> DeviceOwnerCheck {
        let owner = deviceOwner
        return { reason in
            guard case .available = owner.availability() else { return .unavailable }
            switch await owner.authenticate(reason: reason) {
            case .success: return .passed
            case .failure(.cancelled): return .cancelled
            case .failure(.failed): return .failed
            case .failure(.noPasscode), .failure(.unavailable): return .unavailable
            }
        }
    }

    /// Loads the profile again, for pull to refresh.
    public func refreshProfile() async {
        await session.refreshProfile()
    }
}

/// Holds the app's handler. A separate object so the closure above can be built before `self`.
@MainActor
private final class LogoutObserver {
    var handler: (@MainActor () -> Void)?
    private var leave: LeaveUseCase?

    func watch(_ session: SessionViewModel, leave: LeaveUseCase) {
        self.leave = leave
        session.onPresent = leave.forget
        session.onGone = { [weak self] in if leave.isDue() { self?.left() } }
    }

    /// The note goes after the app was told, so that an app that is stopped in between is told again.
    func left() {
        handler?()
        leave?.forget()
    }
}
