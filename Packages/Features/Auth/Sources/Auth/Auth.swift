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
        deviceOwner: any DeviceOwnerAuthenticating
    ) {
        self.baseURL = baseURL
        self.keychain = keychain
        self.transport = transport
        self.deviceOwner = deviceOwner
    }
}

/// The public entry point of the Auth feature: sign-in, the saved session, and the profile.
/// Everything else in the package is internal. The app never sees a token or a session state.
@MainActor
public final class AuthModule {
    private let session: SessionViewModel
    private let login: LoginViewModel
    private let account: AccountSectionViewModel

    public init(configuration: AuthConfiguration) {
        var client = APIClientConfiguration(baseURL: configuration.baseURL)
        client.logSubsystem = "com.moneta.app"
        let repository = RemoteAuthRepository(
            configuration: client,
            transport: configuration.transport,
            keychain: configuration.keychain
        )
        let lock = KeychainAppLockRepository(keychain: configuration.keychain)
        let owner = configuration.deviceOwner
        let session = SessionViewModel(
            restore: RestoreSessionUseCase(repository: repository),
            observeExpiry: ObserveSessionExpiryUseCase(repository: repository),
            loadProfile: LoadProfileUseCase(repository: repository)
        )
        let login = LoginViewModel(login: LoginUseCase(repository: repository)) { profile in
            session.signedIn(profile)
        }
        self.session = session
        self.login = login
        account = AccountSectionViewModel(
            loadSetting: LoadAppLockSettingUseCase(repository: lock, authenticator: owner),
            setLock: SetAppLockUseCase(repository: lock, authenticator: owner),
            logout: LogoutUseCase(repository: repository)
        ) {
            session.loggedOut()
            login.reset()
        }
    }

    /// Wraps the app. Shows a spinner while the saved session is checked, the sign-in screen
    /// when signed out, and `content` when signed in.
    public func makeGate(@ViewBuilder content: @escaping () -> some View) -> some View {
        SessionGateView(session: session, login: login, content: content)
    }

    /// The signed-in person's name and email. Empty until the profile is known.
    public func makeProfileCard() -> some View {
        ProfileCardHost(session: session)
    }

    /// The account part of Settings: the app lock switch and Log out. Logging out sends the
    /// person to the sign-in screen through the gate.
    public func makeAccountSection() -> some View {
        AccountSectionView(viewModel: account)
    }

    /// Loads the profile again, for pull to refresh.
    public func refreshProfile() async {
        await session.refreshProfile()
    }
}
