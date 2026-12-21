import Auth
import Core
import Foundation
import Settings

/// The composition root: the one place that builds the app's objects and hands them
/// down. Plain constructor injection, no framework (see ADR 002).
@MainActor
final class AppEnvironment {
    let router: AppRouter
    let settings: SettingsModule
    let auth: AuthModule

    init(router: AppRouter, settings: SettingsModule, auth: AuthModule) {
        self.router = router
        self.settings = settings
        self.auth = auth
    }

    /// The real environment. UI tests pass `-uiTesting` and get an isolated store, so
    /// they never read or change the language the person saved on the device.
    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        let defaults = defaults(for: arguments)
        return AppEnvironment(
            router: AppRouter(),
            settings: SettingsModule(defaults: defaults),
            auth: AuthModule(configuration: authConfiguration(for: arguments))
        )
    }

    /// `-uiTesting` in a debug build gets a stand-in server and an in-memory Keychain, so UI tests
    /// do not need the mock API and never touch the real session. Release builds ignore the flag.
    static func authConfiguration(
        for arguments: [String],
        info: [String: Any] = Bundle.main.infoDictionary ?? [:]
    ) -> AuthConfiguration {
        #if DEBUG
            if arguments.contains("-uiTesting") { return .uiTesting(uiTestingScenario(from: arguments)) }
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
        guard arguments.contains("-uiTesting") else { return .standard }
        let name = "moneta.uitesting"
        // `init(suiteName:)` only returns nil for the app's own bundle id or the global
        // domain, neither of which this name is. The fallback is not expected to run.
        let defaults = UserDefaults(suiteName: name) ?? .standard
        defaults.removePersistentDomain(forName: name)
        return defaults
    }
}
