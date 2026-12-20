/// Returns the saved language, or the system language when nothing was saved.
struct LoadLanguageUseCase {
    let repository: any LanguagePreferenceRepository

    func execute() -> AppLanguage {
        repository.load() ?? .system
    }
}
