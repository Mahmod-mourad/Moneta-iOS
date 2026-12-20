import Observation

/// State for the Settings screen. Holds no rules: it calls the use cases.
@MainActor
@Observable
final class SettingsViewModel {
    private(set) var language: AppLanguage
    private let changeLanguage: ChangeLanguageUseCase

    init(load: LoadLanguageUseCase, change: ChangeLanguageUseCase) {
        language = load.execute()
        changeLanguage = change
    }

    func select(_ newLanguage: AppLanguage) {
        language = newLanguage
        changeLanguage.execute(newLanguage)
    }
}
