import Foundation

/// Keeps the language in `UserDefaults`. The choice is not sensitive, so no Keychain.
struct UserDefaultsLanguageRepository: LanguagePreferenceRepository {
    static let key = "settings.appLanguage"
    let defaults: UserDefaults

    func load() -> AppLanguage? {
        defaults.string(forKey: Self.key).flatMap(AppLanguage.init(rawValue:))
    }

    func save(_ language: AppLanguage) {
        defaults.set(language.rawValue, forKey: Self.key)
    }
}
