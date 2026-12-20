import Foundation
import Settings

/// The composition root: the one place that builds the app's objects and hands them
/// down. Plain constructor injection, no framework (see ADR 002).
@MainActor
final class AppEnvironment {
    let router: AppRouter
    let settings: SettingsModule

    init(router: AppRouter, settings: SettingsModule) {
        self.router = router
        self.settings = settings
    }

    /// The real environment. UI tests pass `-uiTesting` and get an isolated store, so
    /// they never read or change the language the person saved on the device.
    static func make(arguments: [String] = ProcessInfo.processInfo.arguments) -> AppEnvironment {
        let defaults = defaults(for: arguments)
        return AppEnvironment(router: AppRouter(), settings: SettingsModule(defaults: defaults))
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
