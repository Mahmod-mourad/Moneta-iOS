import Auth
import Core
import Foundation
import Glance
import Observability
import Settings
import Transfers

/// How the app is put together when it starts: the real parts, or the stand-ins of a UI test.
extension AppEnvironment {
    private static let keychain = SystemKeychain(service: "com.moneta.app.session")

    /// The real environment. UI tests pass `-uiTesting` and get an isolated store, so
    /// they never read or change the language the person saved on the device.
    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        let signer = signer(for: arguments)
        if !isUITesting(arguments) {
            FreshInstall.prepare {
                try keychain.removeAll()
                try signer.deleteKey()
            }
        }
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
            defaults: defaults,
            signer: signer
        )
    }

    private static func signer(for arguments: [String]) -> any TransferSigner {
        #if DEBUG
            if isUITesting(arguments) { return StandInSigner(arguments: arguments) }
        #endif
        return PhoneTransferSigner()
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

    /// `-uiTesting` gets a fresh temporary folder, or with `-uiTestingFolder <name>` the one of an earlier launch.
    static func storage(for arguments: [String]) -> UserStorage {
        guard isUITesting(arguments) else { return UserStorage() }
        let name = arguments.firstIndex(of: "-uiTestingFolder")
            .flatMap { arguments.indices.contains($0 + 1) ? arguments[$0 + 1] : nil } ?? UUID().uuidString
        return UserStorage(root: URL.temporaryDirectory.appending(path: "uitesting-\(name)"))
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
        return AuthConfiguration(baseURL: baseURL, keychain: keychain)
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
